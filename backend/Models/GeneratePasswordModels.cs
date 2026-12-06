using System.Text.Json.Serialization;

namespace Backend.Models;

/// <summary>
/// Request payload for generating a password or passphrase.
/// </summary>
public record GeneratePasswordRequest(
    [property: JsonPropertyName("length")] int? Length = null,
    [property: JsonPropertyName("number")] bool? Number = null,
    [property: JsonPropertyName("symbol")] bool? Symbol = null,
    [property: JsonPropertyName("mode")] string? Mode = null,
    [property: JsonPropertyName("wordCount")] int? WordCount = null,
    [property: JsonPropertyName("separator")] string? Separator = null,
    [property: JsonPropertyName("capitalize")] bool? Capitalize = null
);

/// <summary>
/// Response payload containing the generated password or passphrase.
/// </summary>
public record GeneratePasswordResponse(
    [property: JsonPropertyName("password")] string Password
);
