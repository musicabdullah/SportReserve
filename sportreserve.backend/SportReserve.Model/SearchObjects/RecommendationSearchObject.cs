using System.ComponentModel.DataAnnotations;
using SportReserve.Model.Constants;

namespace SportReserve.Model.SearchObjects;

public class RecommendationSearchObject
{
    [Range(1, RecommendationRules.MaxTake, ErrorMessage = "Broj preporuka mora biti između {1} i {2}.")]
    public int Take { get; set; } = RecommendationRules.DefaultTake;
}
