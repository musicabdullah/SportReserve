using System.Linq.Expressions;
using MapsterMapper;
using Microsoft.EntityFrameworkCore;
using SportReserve.Model.Constants;
using SportReserve.Model.Exceptions;
using SportReserve.Model.Requests;
using SportReserve.Model.Responses;
using SportReserve.Model.SearchObjects;
using SportReserve.Services.Database;
using SportReserve.Services.Database.Entities;

namespace SportReserve.Services.Services;

// Sistemske statuse koristi tok rezervacije preko Code, pa moraju postojati i biti aktivni.
// Administrator im smije promijeniti naziv, opis, boju i uračunavanje u vrijednost.
public class ReservationStatusService(SportReserveDbContext context, IMapper mapper, ReferenceDataCache cache)
    : BaseReferenceService<ReservationStatusResponse, ReferenceSearchObject, ReservationStatus, ReservationStatusRequest, ReservationStatusRequest>(
        context, mapper, cache)
{
    protected override string NotFoundMessage => "Status rezervacije ne postoji.";

    protected override string Label => "Status";

    protected override Expression<Func<ReservationStatus, bool>> InUse => status =>
        Context.Reservations.Any(reservation => reservation.ReservationStatusId == status.Id)
        || Context.ReservationStatusHistory.Any(history => history.OldStatusId == status.Id || history.NewStatusId == status.Id);

    protected override async Task BeforeUpdateAsync(
        ReservationStatus entity, ReservationStatusRequest request, CancellationToken cancellationToken)
    {
        await base.BeforeUpdateAsync(entity, request, cancellationToken);

        if (entity.IsSystem && !request.IsActive)
        {
            throw new BusinessException("Sistemski status se ne može deaktivirati.");
        }

        if (entity.Code == ReservationStatusCodes.Cancelled && request.CountsTowardsValue)
        {
            throw new BusinessException("Status otkazane rezervacije se ne može uračunati u vrijednost.");
        }
    }

    protected override async Task BeforeDeleteAsync(ReservationStatus entity, CancellationToken cancellationToken)
    {
        if (entity.IsSystem)
        {
            throw new BusinessException("Sistemski status se ne može obrisati.");
        }

        ThrowIfInUse(
            $"{Label} {entity.Name}",
            ("rezervacije", await Context.Reservations.CountAsync(
                reservation => reservation.ReservationStatusId == entity.Id, cancellationToken)),
            ("historija statusa", await Context.ReservationStatusHistory.CountAsync(
                history => history.OldStatusId == entity.Id || history.NewStatusId == entity.Id, cancellationToken)));
    }
}
