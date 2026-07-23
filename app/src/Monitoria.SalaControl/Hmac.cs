using System.Security.Cryptography;
using System.Text;

namespace Monitoria.SalaControl
{
    /// <summary>
    /// HMAC-SHA256 in hexadecimal, matching HealthController exactly. The signature
    /// covers the UTF-8 request-body bytes and authenticates control-server reports.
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
