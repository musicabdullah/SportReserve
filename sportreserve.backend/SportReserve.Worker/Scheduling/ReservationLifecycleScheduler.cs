using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using SportReserve.Services.Configuration;
using SportReserve.Services.Services;

namespace SportReserve.Worker.Scheduling;

// Periodično otkazuje rezervacije kojima je istekao rok potvrde i završava one čiji je termin prošao. Svaki posao
// ima svoj period; prvi ciklus ide odmah pri startu, da se pospremi ono što je zaostalo dok Worker nije radio.
public class ReservationLifecycleScheduler(
    IServiceScopeFactory scopeFactory,
    IOptions<SchedulerOptions> options,
    TimeProvider timeProvider,
    ILogger<ReservationLifecycleScheduler> logger) : BackgroundService
{
    protected override Task ExecuteAsync(CancellationToken stoppingToken) =>
        Task.WhenAll(
            RunPeriodicallyAsync(
                TimeSpan.FromSeconds(options.Value.HoldExpiryIntervalSeconds),
                (service, nowUtc, cancellationToken) => service.ExpireHoldsAsync(nowUtc, cancellationToken),
                "Otkazano {Count} rezervacija kojima je istekao rok potvrde.",
                "Istek rezervacija na čekanju nije uspio, pokušavam u sljedećem ciklusu.",
                stoppingToken),
            RunPeriodicallyAsync(
                TimeSpan.FromMinutes(options.Value.CompletionIntervalMinutes),
                (service, nowUtc, cancellationToken) => service.CompleteFinishedAsync(nowUtc, cancellationToken),
                "Završeno {Count} rezervacija čiji je termin prošao.",
                "Završavanje rezervacija nije uspjelo, pokušavam u sljedećem ciklusu.",
                stoppingToken));

    private async Task RunPeriodicallyAsync(
        TimeSpan period,
        Func<ReservationLifecycleService, DateTime, CancellationToken, Task<int>> runBatch,
        string doneMessage,
        string failedMessage,
        CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(period, timeProvider);
        try
        {
            do
            {
                await RunCycleAsync(runBatch, doneMessage, failedMessage, stoppingToken);
            }
            while (await timer.WaitForNextTickAsync(stoppingToken));
        }
        catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
        {
            logger.LogInformation("Worker se gasi, zakazivač rezervacija staje.");
        }
    }

    // Serije se ponavljaju dok ne dođe nepotpuna. Svaka ima svoj scope (DbContext), pa greška jedne ne ostavlja
    // praćene izmjene sljedećoj.
    private async Task RunCycleAsync(
        Func<ReservationLifecycleService, DateTime, CancellationToken, Task<int>> runBatch,
        string doneMessage,
        string failedMessage,
        CancellationToken stoppingToken)
    {
        var nowUtc = timeProvider.GetUtcNow().UtcDateTime;
        var total = 0;
        try
        {
            int changed;
            do
            {
                await using var scope = scopeFactory.CreateAsyncScope();
                var service = scope.ServiceProvider.GetRequiredService<ReservationLifecycleService>();
                changed = await runBatch(service, nowUtc, stoppingToken);
                total += changed;
            }
            while (changed == ReservationLifecycleService.BatchSize);
        }
        catch (DbUpdateConcurrencyException)
        {
            logger.LogWarning("Rezervaciju je istovremeno promijenio API, serija se ponavlja u sljedećem ciklusu.");
        }
        catch (Exception exception) when (!stoppingToken.IsCancellationRequested)
        {
            logger.LogError(exception, failedMessage);
        }

        if (total > 0)
        {
            logger.LogInformation(doneMessage, total);
        }
    }
}
