using System.Globalization;
using Backend.Models;
using Backend.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Backend.Services;

/// <summary>
/// Provides Entity Framework Core persistence for saved password entries.
/// </summary>
public class SavedPasswordRepository
{
    public const int MaxServiceNameLength = SavedPasswordEntity.MaxServiceNameLength;
    public const int MaxUsernameLength = SavedPasswordEntity.MaxUsernameLength;
    public const int MaxPasswordLength = SavedPasswordEntity.MaxPasswordLength;
    public const int MaxNotesLength = SavedPasswordEntity.MaxNotesLength;
    public const int MaxSearchLength = 100;

    private readonly PasswordsDbContext _dbContext;

    public SavedPasswordRepository(PasswordsDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    /// <summary>
    /// Retrieves saved passwords ordered from most recent to oldest, optionally filtered by service name, username, or notes.
    /// </summary>
    public async Task<IReadOnlyList<SavedPasswordResponse>> GetAllAsync(
        string? search = null,
        CancellationToken cancellationToken = default)
    {
        IQueryable<SavedPasswordEntity> query = _dbContext.SavedPasswords.AsNoTracking();
        string? trimmedSearch = search?.Trim();

        if (!string.IsNullOrEmpty(trimmedSearch))
        {
            string pattern = $"%{EscapeLikePattern(trimmedSearch)}%";
            query = query.Where(entry =>
                EF.Functions.Like(entry.ServiceName, pattern, @"\") ||
                EF.Functions.Like(entry.Username, pattern, @"\") ||
                (entry.Notes != null && EF.Functions.Like(entry.Notes, pattern, @"\")));
        }

        return await query
            .OrderByDescending(entry => entry.Id)
            .Select(entry => new SavedPasswordResponse(
                entry.Id,
                entry.ServiceName,
                entry.Username,
                entry.Password,
                entry.Notes,
                entry.CreatedAt))
            .ToListAsync(cancellationToken);
    }

    /// <summary>
    /// Retrieves a single saved password by its identifier.
    /// </summary>
    public async Task<SavedPasswordResponse?> GetByIdAsync(long id, CancellationToken cancellationToken = default)
    {
        return await _dbContext.SavedPasswords
            .AsNoTracking()
            .Where(entry => entry.Id == id)
            .Select(entry => new SavedPasswordResponse(
                entry.Id,
                entry.ServiceName,
                entry.Username,
                entry.Password,
                entry.Notes,
                entry.CreatedAt))
            .FirstOrDefaultAsync(cancellationToken);
    }

    /// <summary>
    /// Inserts a new saved password entry and returns the stored record.
    /// </summary>
    public async Task<SavedPasswordResponse> CreateAsync(
        string serviceName,
        string username,
        string password,
        string? notes = null,
        CancellationToken cancellationToken = default)
    {
        string createdAt = DateTime.UtcNow.ToString("yyyy-MM-ddTHH:mm:ssZ", CultureInfo.InvariantCulture);

        var entity = new SavedPasswordEntity
        {
            ServiceName = serviceName,
            Username = username,
            Password = password,
            Notes = notes,
            CreatedAt = createdAt
        };

        _dbContext.SavedPasswords.Add(entity);
        await _dbContext.SaveChangesAsync(cancellationToken);

        return MapToResponse(entity);
    }

    /// <summary>
    /// Updates an existing saved password entry by its identifier and returns the updated record, or null if not found.
    /// </summary>
    public async Task<SavedPasswordResponse?> UpdateAsync(
        long id,
        string serviceName,
        string username,
        string password,
        string? notes = null,
        CancellationToken cancellationToken = default)
    {
        var entity = await _dbContext.SavedPasswords
            .FirstOrDefaultAsync(entry => entry.Id == id, cancellationToken);

        if (entity is null)
        {
            return null;
        }

        entity.ServiceName = serviceName;
        entity.Username = username;
        entity.Password = password;
        entity.Notes = notes;

        await _dbContext.SaveChangesAsync(cancellationToken);

        return MapToResponse(entity);
    }

    /// <summary>
    /// Deletes a saved password entry by its identifier.
    /// </summary>
    public async Task<bool> DeleteAsync(long id, CancellationToken cancellationToken = default)
    {
        int affectedRows = await _dbContext.SavedPasswords
            .Where(entry => entry.Id == id)
            .ExecuteDeleteAsync(cancellationToken);

        return affectedRows > 0;
    }

    private static string EscapeLikePattern(string value)
    {
        return value
            .Replace(@"\", @"\\", StringComparison.Ordinal)
            .Replace("%", @"\%", StringComparison.Ordinal)
            .Replace("_", @"\_", StringComparison.Ordinal);
    }

    private static SavedPasswordResponse MapToResponse(SavedPasswordEntity entity)
    {
        return new SavedPasswordResponse(
            Id: entity.Id,
            ServiceName: entity.ServiceName,
            Username: entity.Username,
            Password: entity.Password,
            Notes: entity.Notes,
            CreatedAt: entity.CreatedAt
        );
    }
}
