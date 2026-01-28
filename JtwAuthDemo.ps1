# ============================================
# JWT Authentication Demo - Version Corrigee
# ============================================

Write-Host "JWT Authentication Demo Setup" -ForegroundColor Cyan
Write-Host "====================================="

# Verification .NET
$dotnetVersion = dotnet --version 2>$null
if (-not $dotnetVersion) {
    Write-Host "ERROR: .NET SDK required. Download from: https://dotnet.microsoft.com" -ForegroundColor Red
    exit 1
}

Write-Host "OK: .NET found: $dotnetVersion" -ForegroundColor Green

# Create project directory
$projectDir = "JwtAuthDemo"
if (Test-Path $projectDir) { 
    Write-Host "WARNING: Cleaning old project..." -ForegroundColor Yellow
    Remove-Item $projectDir -Recurse -Force 
}

New-Item $projectDir -Type Directory | Out-Null
Set-Location $projectDir

# Create .csproj file
@'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <OutputType>Exe</OutputType>
    <TargetFramework>net8.0</TargetFramework>
    <ImplicitUsings>enable</ImplicitUsings>
    <Nullable>enable</Nullable>
  </PropertyGroup>
  <ItemGroup>
    <PackageReference Include="System.IdentityModel.Tokens.Jwt" Version="7.1.2" />
    <PackageReference Include="Microsoft.IdentityModel.Tokens" Version="7.1.2" />
  </ItemGroup>
</Project>
'@ | Out-File "JwtAuthDemo.csproj"

# Create C# program
@'
using System;
using System.Collections.Generic;
using System.Text;
using System.Security.Claims;
using System.Security.Cryptography;
using Microsoft.IdentityModel.Tokens;
using System.IdentityModel.Tokens.Jwt;

namespace JwtAuthDemo
{
    class Program
    {
        // Secret key for JWT signing
        private static readonly string SecretKey = "your-very-long-secret-key-for-jwt-signing-256-bit!";
        private static readonly SymmetricSecurityKey SecurityKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(SecretKey));
        
        // Simulated user database
        private static readonly Dictionary<string, string> Users = new Dictionary<string, string>
        {
            { "alice", "password123" },
            { "bob", "securepass" },
            { "admin", "admin123" },
            { "clement", "demo123" }
        };
        
        // Token blacklist (in production, use Redis or database)
        private static readonly HashSet<string> BlacklistedTokens = new HashSet<string>();
        
        static void Main(string[] args)
        {
            Console.WriteLine("=== Complete JWT Authentication Demo ===");
            Console.WriteLine("========================================\n");
            
            string currentToken = null;
            string currentUser = null;
            bool running = true;
            
            while (running)
            {
                Console.WriteLine("\n=== MAIN MENU ===");
                Console.WriteLine("1. Login (get token)");
                Console.WriteLine("2. Validate token");
                Console.WriteLine("3. Access protected resource");
                Console.WriteLine("4. Refresh token");
                Console.WriteLine("5. Logout");
                Console.WriteLine("6. Test with different users");
                Console.WriteLine("7. Exit");
                Console.Write("\nYour choice: ");
                
                var choice = Console.ReadLine();
                
                switch (choice)
                {
                    case "1": // Login
                        Console.Write("\nUsername: ");
                        var username = Console.ReadLine();
                        Console.Write("Password: ");
                        var password = ReadPassword();
                        
                        if (AuthenticateUser(username, password))
                        {
                            currentToken = GenerateToken(username);
                            currentUser = username;
                            Console.WriteLine("\nSUCCESS: Login successful!");
                            Console.WriteLine($"User: {username}");
                            Console.WriteLine($"JWT Token: {currentToken.Substring(0, 40)}...");
                            Console.WriteLine($"Total length: {currentToken.Length} characters");
                            
                            // Show claims
                            var tokenHandler = new JwtSecurityTokenHandler();
                            var jwtToken = tokenHandler.ReadJwtToken(currentToken);
                            Console.WriteLine("\nToken claims:");
                            foreach (var claim in jwtToken.Claims)
                            {
                                Console.WriteLine($"  {claim.Type}: {claim.Value}");
                            }
                        }
                        else
                        {
                            Console.WriteLine("\nERROR: Invalid credentials!");
                        }
                        break;
                        
                    case "2": // Validate
                        if (string.IsNullOrEmpty(currentToken))
                        {
                            Console.WriteLine("\nWARNING: No token available. Please login first.");
                            break;
                        }
                        
                        Console.WriteLine("\nValidating token...");
                        var validationResult = ValidateToken(currentToken);
                        
                        if (validationResult.IsValid && !BlacklistedTokens.Contains(currentToken))
                        {
                            Console.WriteLine("SUCCESS: Token valid!");
                            Console.WriteLine($"User: {validationResult.Username}");
                            Console.WriteLine($"Issuer: {validationResult.Issuer}");
                            Console.WriteLine($"Expires: {validationResult.Expires}");
                            Console.WriteLine($"Unique ID: {validationResult.JwtId}");
                        }
                        else
                        {
                            Console.WriteLine("ERROR: Token invalid or expired!");
                            if (BlacklistedTokens.Contains(currentToken))
                            {
                                Console.WriteLine("WARNING: This token has been revoked (logout).");
                            }
                        }
                        break;
                        
                    case "3": // Protected resource
                        if (string.IsNullOrEmpty(currentToken))
                        {
                            Console.WriteLine("\nWARNING: Please login first to access resources.");
                            break;
                        }
                        
                        var accessCheck = ValidateToken(currentToken);
                        if (accessCheck.IsValid && !BlacklistedTokens.Contains(currentToken))
                        {
                            Console.WriteLine("\nACCESS GRANTED");
                            Console.WriteLine("==================================");
                            Console.WriteLine("Protected Resource - Sensitive Data");
                            Console.WriteLine("==================================");
                            Console.WriteLine($"Welcome, {accessCheck.Username} !");
                            Console.WriteLine("\nConfidential data:");
                            Console.WriteLine("- Quarterly revenue: 2.5M EUR");
                            Console.WriteLine("- New clients: 147");
                            Console.WriteLine("- Active projects: 12");
                            Console.WriteLine("- Next review: 15/01/2024");
                            Console.WriteLine("==================================");
                        }
                        else
                        {
                            Console.WriteLine("\nACCESS DENIED");
                            Console.WriteLine("Token invalid, expired or revoked.");
                        }
                        break;
                        
                    case "4": // Refresh
                        if (string.IsNullOrEmpty(currentToken))
                        {
                            Console.WriteLine("\nWARNING: No token to refresh.");
                            break;
                        }
                        
                        Console.WriteLine("\nRefreshing token...");
                        var refreshCheck = ValidateToken(currentToken, validateLifetime: false);
                        
                        if (refreshCheck.IsValid && !BlacklistedTokens.Contains(currentToken))
                        {
                            // Add old token to blacklist
                            BlacklistedTokens.Add(currentToken);
                            
                            // Generate new token
                            currentToken = GenerateToken(refreshCheck.Username);
                            Console.WriteLine("SUCCESS: Token refreshed!");
                            Console.WriteLine($"New token: {currentToken.Substring(0, 40)}...");
                        }
                        else
                        {
                            Console.WriteLine("ERROR: Cannot refresh token.");
                            Console.WriteLine("Please login again.");
                            currentToken = null;
                            currentUser = null;
                        }
                        break;
                        
                    case "5": // Logout
                        if (!string.IsNullOrEmpty(currentToken))
                        {
                            BlacklistedTokens.Add(currentToken);
                            Console.WriteLine($"\nSUCCESS: Logout successful. Goodbye, {currentUser}!");
                            currentToken = null;
                            currentUser = null;
                        }
                        else
                        {
                            Console.WriteLine("\nINFO: No active session.");
                        }
                        break;
                        
                    case "6": // Test users
                        Console.WriteLine("\nAvailable test users:");
                        Console.WriteLine("=========================");
                        foreach (var user in Users)
                        {
                            Console.WriteLine($"- {user.Key} / {user.Value}");
                        }
                        Console.WriteLine("=========================");
                        break;
                        
                    case "7": // Exit
                        running = false;
                        Console.WriteLine("\nGoodbye!");
                        break;
                        
                    default:
                        Console.WriteLine("\nERROR: Invalid choice. Please try again.");
                        break;
                }
            }
        }
        
        static bool AuthenticateUser(string username, string password)
        {
            return Users.TryGetValue(username, out var storedPassword) && storedPassword == password;
        }
        
        static string GenerateToken(string username)
        {
            var tokenHandler = new JwtSecurityTokenHandler();
            var tokenDescriptor = new SecurityTokenDescriptor
            {
                Subject = new ClaimsIdentity(new[]
                {
                    new Claim(ClaimTypes.Name, username),
                    new Claim(ClaimTypes.Role, username == "admin" ? "Administrator" : "User"),
                    new Claim(JwtRegisteredClaimNames.Jti, Guid.NewGuid().ToString()),
                    new Claim(JwtRegisteredClaimNames.Iss, "DemoAuthServer"),
                    new Claim(JwtRegisteredClaimNames.Aud, "DemoClientApp"),
                    new Claim(JwtRegisteredClaimNames.Iat, DateTimeOffset.UtcNow.ToUnixTimeSeconds().ToString(), ClaimValueTypes.Integer64),
                    new Claim("custom_data", "sample_value_2024")
                }),
                Expires = DateTime.UtcNow.AddMinutes(30),
                Issuer = "DemoAuthServer",
                Audience = "DemoClientApp",
                SigningCredentials = new SigningCredentials(SecurityKey, SecurityAlgorithms.HmacSha256Signature)
            };
            
            var token = tokenHandler.CreateToken(tokenDescriptor);
            return tokenHandler.WriteToken(token);
        }
        
        static (bool IsValid, string Username, string Issuer, string Expires, string JwtId) ValidateToken(string token, bool validateLifetime = true)
        {
            if (string.IsNullOrEmpty(token))
                return (false, null, null, null, null);
                
            var tokenHandler = new JwtSecurityTokenHandler();
            var validationParameters = new TokenValidationParameters
            {
                ValidateIssuerSigningKey = true,
                IssuerSigningKey = SecurityKey,
                ValidateIssuer = true,
                ValidIssuer = "DemoAuthServer",
                ValidateAudience = true,
                ValidAudience = "DemoClientApp",
                ValidateLifetime = validateLifetime,
                ClockSkew = TimeSpan.Zero
            };
            
            try
            {
                var principal = tokenHandler.ValidateToken(token, validationParameters, out var validatedToken);
                var jwtToken = (JwtSecurityToken)validatedToken;
                
                var username = principal.Identity.Name;
                var issuer = jwtToken.Issuer;
                var expires = jwtToken.ValidTo.ToLocalTime().ToString("dd/MM/yyyy HH:mm:ss");
                var jwtId = jwtToken.Id;
                
                return (true, username, issuer, expires, jwtId);
            }
            catch (Exception)
            {
                return (false, null, null, null, null);
            }
        }
        
        static string ReadPassword()
        {
            var password = new StringBuilder();
            while (true)
            {
                var key = Console.ReadKey(true);
                if (key.Key == ConsoleKey.Enter)
                    break;
                if (key.Key == ConsoleKey.Backspace && password.Length > 0)
                {
                    password.Remove(password.Length - 1, 1);
                    Console.Write("\b \b");
                }
                else if (!char.IsControl(key.KeyChar))
                {
                    password.Append(key.KeyChar);
                    Console.Write("*");
                }
            }
            Console.WriteLine();
            return password.ToString();
        }
    }
}
'@ | Out-File "Program.cs"

Write-Host ""
Write-Host "Installing NuGet packages..." -ForegroundColor Cyan
dotnet restore 2>$null

Write-Host ""
Write-Host "Building application..." -ForegroundColor Cyan
dotnet build 2>$null

Write-Host ""
Write-Host "Starting demo..." -ForegroundColor Green
Write-Host "====================================="
Write-Host ""

dotnet run

# Return to parent directory and optional cleanup
Set-Location ..
Write-Host ""
Write-Host "====================================="
$cleanup = Read-Host "Do you want to delete the demo project? (Y/N)"
if ($cleanup -eq 'Y' -or $cleanup -eq 'y') {
    if (Test-Path $projectDir) {
        Remove-Item $projectDir -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "Project cleaned successfully" -ForegroundColor Green
    }
}

Write-Host ""
Write-Host "Demo completed!" -ForegroundColor Green