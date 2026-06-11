using System.Configuration;
using System.Data.SqlClient;

namespace Monitoria.Web.Data
{
    public static class Db
    {
        public static SqlConnection Open()
        {
            var cs = ConfigurationManager.ConnectionStrings["Monitoria"].ConnectionString;
            var conn = new SqlConnection(cs);
            conn.Open();
            return conn;
        }
    }
}
