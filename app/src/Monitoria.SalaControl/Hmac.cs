using System.Security.Cryptography;
using System.Text;

namespace Monitoria.SalaControl
{
    /// <summary>
    /// HMAC-SHA256 em hex — MESMO esquema do HealthController (assinatura sobre os
    /// bytes UTF-8 do corpo). É o que faz o back confiar no reporte do servidor.
    /// </summary>
    public static class Hmac
    {
        public static string Sha256Hex(string secret, string body)
        {
            using (var h = new HMACSHA256(Encoding.UTF8.GetBytes(secret)))
            {
                var hash = h.ComputeHash(Encoding.UTF8.GetBytes(body));
                var sb = new StringBuilder(hash.Length * 2);
                foreach (var b in hash) sb.Append(b.ToString("x2"));
                return sb.ToString();
            }
        }
    }
}
