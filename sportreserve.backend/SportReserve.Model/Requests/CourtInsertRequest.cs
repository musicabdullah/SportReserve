using System.ComponentModel.DataAnnotations;

namespace SportReserve.Model.Requests;

public class CourtInsertRequest : CourtUpdateRequest
{
    [Range(1, int.MaxValue, ErrorMessage = "Objekat je obavezan.")]
    public int SportsFacilityId { get; set; }
}
