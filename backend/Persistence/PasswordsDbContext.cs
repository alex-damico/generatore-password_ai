using Microsoft.EntityFrameworkCore;

namespace Backend.Persistence;

/// <summary>
/// Entity Framework Core database context for saved password entries.
/// </summary>
public class PasswordsDbContext : DbContext
{
    public PasswordsDbContext(DbContextOptions<PasswordsDbContext> options)
        : base(options)
    {
    }

    public DbSet<SavedPasswordEntity> SavedPasswords => Set<SavedPasswordEntity>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<SavedPasswordEntity>(entity =>
        {
            entity.ToTable("saved_passwords");

            entity.HasKey(e => e.Id);

            entity.Property(e => e.Id)
                .HasColumnName("id")
                .HasColumnType("INTEGER")
                .HasColumnOrder(0)
                .ValueGeneratedOnAdd();

            entity.Property(e => e.ServiceName)
                .HasColumnName("service_name")
                .HasColumnType("TEXT")
                .HasColumnOrder(1)
                .HasMaxLength(SavedPasswordEntity.MaxServiceNameLength)
                .IsRequired();

            entity.Property(e => e.Username)
                .HasColumnName("username")
                .HasColumnType("TEXT")
                .HasColumnOrder(2)
                .HasMaxLength(SavedPasswordEntity.MaxUsernameLength)
                .IsRequired();

            entity.Property(e => e.Password)
                .HasColumnName("password")
                .HasColumnType("TEXT")
                .HasColumnOrder(3)
                .HasMaxLength(SavedPasswordEntity.MaxPasswordLength)
                .IsRequired();

            entity.Property(e => e.Notes)
                .HasColumnName("notes")
                .HasColumnType("TEXT")
                .HasColumnOrder(4)
                .HasMaxLength(SavedPasswordEntity.MaxNotesLength)
                .IsRequired(false);

            entity.Property(e => e.CreatedAt)
                .HasColumnName("created_at")
                .HasColumnType("TEXT")
                .HasColumnOrder(5)
                .IsRequired();
        });
    }
}
