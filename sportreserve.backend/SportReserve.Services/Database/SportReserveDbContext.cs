using Microsoft.EntityFrameworkCore;

namespace SportReserve.Services.Database;

public class SportReserveDbContext(DbContextOptions<SportReserveDbContext> options) : DbContext(options);
