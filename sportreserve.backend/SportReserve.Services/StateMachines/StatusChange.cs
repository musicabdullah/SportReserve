using SportReserve.Model.Enums;

namespace SportReserve.Services.StateMachines;

// Ko mijenja status i zašto. Korisnik i administrator imaju ChangedByUserId, a sistem nema.
public record StatusChange(
    StatusChangeActor Actor,
    int? ChangedByUserId,
    int? CancellationReasonId = null,
    string? Note = null);
