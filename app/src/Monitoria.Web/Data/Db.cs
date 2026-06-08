using System.Configuration;
using Npgsql;

namespace Monitoria.Web.Data
{
    public static class Db
    {
        public static NpgsqlConnection Open()
        {
            var cs = ConfigurationManager.ConnectionStrings["Monitoria"].ConnectionString;
            var conn = new NpgsqlConnection(cs);
            conn.Open();
            return conn;
        }
    }
}
