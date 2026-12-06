using System.Security.Cryptography;

namespace Backend.Services;

/// <summary>
/// Provides cryptographically secure random password generation.
/// </summary>
public static class PasswordGeneratorService
{
    public const int DefaultLength = 16;
    public const int MaxLength = 256;

    private const string LowercaseLetters = "abcdefghijklmnopqrstuvwxyz";
    private const string UppercaseLetters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
    private const string Digits = "0123456789";
    private const string SpecialCharacters = "!@#$%^&*()_+-=[]{}|;:,.<>?";

    public static string GeneratePassword(int length, bool includeNumbers, bool includeSymbols)
    {
        if (length <= 0)
        {
            length = DefaultLength;
        }

        var pool = LowercaseLetters + UppercaseLetters;
        if (includeNumbers) pool += Digits;
        if (includeSymbols) pool += SpecialCharacters;

        char[] passwordChars = new char[length];
        int currentIndex = 0;

        // Ensure at least one character from each requested category if length allows
        var requiredSets = new List<string> { LowercaseLetters, UppercaseLetters };
        if (includeNumbers) requiredSets.Add(Digits);
        if (includeSymbols) requiredSets.Add(SpecialCharacters);

        if (length >= requiredSets.Count)
        {
            foreach (var set in requiredSets)
            {
                passwordChars[currentIndex++] = set[RandomNumberGenerator.GetInt32(set.Length)];
            }
        }

        // Fill remaining length from the combined character pool
        while (currentIndex < length)
        {
            passwordChars[currentIndex++] = pool[RandomNumberGenerator.GetInt32(pool.Length)];
        }

        // Cryptographically shuffle the generated characters
        RandomNumberGenerator.Shuffle<char>(passwordChars);

        return new string(passwordChars);
    }
}
