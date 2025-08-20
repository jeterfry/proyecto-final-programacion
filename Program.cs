
using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;

namespace PersonalFinanceManager
{
    public class Usuario
    {
        public int UserId { get; set; }
        public string Username { get; set; } = "";
        public string FullName { get; set; } = "";
        public string? Email { get; set; }
    }

    public class Categoria
    {
        public int CategoryId { get; set; }
        public int UserId { get; set; }
        public string Name { get; set; } = "";
        public char Type { get; set; } // 'I' or 'E'
    }

    public class Transaccion
    {
        public long TransactionId { get; set; }
        public int UserId { get; set; }
        public int CategoryId { get; set; }
        public decimal Amount { get; set; }
        public DateTime TxnDate { get; set; }
        public string? Notes { get; set; }
    }

    public class Db
    {
        private readonly string _cs;
        public Db(string connectionString) => _cs = connectionString;

        public int AddUser(string username, string fullName, string? email)
        {
            using var cn = new SqlConnection(_cs);
            using var cmd = new SqlCommand("pfm.usp_AddUser", cn) { CommandType = CommandType.StoredProcedure };
            cmd.Parameters.AddWithValue("@Username", username);
            cmd.Parameters.AddWithValue("@FullName", fullName);
            cmd.Parameters.AddWithValue("@Email", (object?)email ?? DBNull.Value);
            cn.Open();
            var result = cmd.ExecuteScalar();
            return Convert.ToInt32(result);
        }

        public int AddCategory(int userId, string name, char type)
        {
            using var cn = new SqlConnection(_cs);
            using var cmd = new SqlCommand("pfm.usp_AddCategory", cn) { CommandType = CommandType.StoredProcedure };
            cmd.Parameters.AddWithValue("@UserId", userId);
            cmd.Parameters.AddWithValue("@Name", name);
            cmd.Parameters.AddWithValue("@Type", type);
            cn.Open();
            var result = cmd.ExecuteScalar();
            return Convert.ToInt32(result);
        }

        public long AddTransaction(int userId, int categoryId, decimal amount, DateTime txnDate, string? notes)
        {
            using var cn = new SqlConnection(_cs);
            using var cmd = new SqlCommand("pfm.usp_AddTransaction", cn) { CommandType = CommandType.StoredProcedure };
            cmd.Parameters.AddWithValue("@UserId", userId);
            cmd.Parameters.AddWithValue("@CategoryId", categoryId);
            cmd.Parameters.AddWithValue("@Amount", amount);
            cmd.Parameters.AddWithValue("@TxnDate", txnDate.Date);
            cmd.Parameters.AddWithValue("@Notes", (object?)notes ?? DBNull.Value);
            cn.Open();
            var result = cmd.ExecuteScalar();
            return Convert.ToInt64(result);
        }

        public void GetMonthlyReport(int userId, int year, int month)
        {
            using var cn = new SqlConnection(_cs);
            using var cmd = new SqlCommand("pfm.usp_GetMonthlyReport", cn) { CommandType = CommandType.StoredProcedure };
            cmd.Parameters.AddWithValue("@UserId", userId);
            cmd.Parameters.AddWithValue("@Year", year);
            cmd.Parameters.AddWithValue("@Month", month);
            cn.Open();
            using var reader = cmd.ExecuteReader();

            Console.WriteLine($"Resumen por categoría - {year}-{month:D2}");
            Console.WriteLine("-----------------------------------------");
            Console.WriteLine("Tipo | Categoría                 | Total");
            Console.WriteLine("-----+---------------------------+-------");
            while (reader.Read())
            {
                var type = reader.GetString(0);
                var cat = reader.GetString(1);
                var total = reader.GetDecimal(2);
                Console.WriteLine($"{type}    | {cat,-25} | {total,8:C2}");
            }

            if (reader.NextResult())
            {
                Console.WriteLine();
                if (reader.Read())
                {
                    var totalIncome = reader.GetDecimal(3);
                    var totalExpense = reader.GetDecimal(4);
                    var net = reader.GetDecimal(5);
                    Console.WriteLine($"Total Ingresos: {totalIncome:C2}");
                    Console.WriteLine($"Total Gastos  : {totalExpense:C2}");
                    Console.WriteLine($"Balance Neto  : {net:C2}");
                }
            }
        }
    }

    class Program
    {
        static void Main(string[] args)
        {
            Console.OutputEncoding = System.Text.Encoding.UTF8;
            Console.WriteLine("=== Gestor de Finanzas Personales (Consola) ===");

            // Cambia este connection string a tu servidor SQL Server
            var connectionString = "Server=localhost;Database=PersonalFinanceDB;Trusted_Connection=True;TrustServerCertificate=True;";

            var db = new Db(connectionString);
            bool salir = false;
            while (!salir)
            {
                Console.WriteLine();
                Console.WriteLine("1) Crear usuario");
                Console.WriteLine("2) Crear categoría");
                Console.WriteLine("3) Registrar transacción");
                Console.WriteLine("4) Reporte mensual");
                Console.WriteLine("0) Salir");
                Console.Write("Elige una opción: ");
                var opt = Console.ReadLine();

                try
                {
                    switch (opt)
                    {
                        case "1":
                            Console.Write("Username: "); var u = Console.ReadLine() ?? "";
                            Console.Write("Nombre completo: "); var fn = Console.ReadLine() ?? "";
                            Console.Write("Email (opcional): "); var em = Console.ReadLine();
                            var newUserId = db.AddUser(u, fn, string.IsNullOrWhiteSpace(em) ? null : em);
                            Console.WriteLine($"Usuario creado con ID: {newUserId}");
                            break;

                        case "2":
                            Console.Write("UserId: "); var uid = int.Parse(Console.ReadLine() ?? "0");
                            Console.Write("Nombre de categoría: "); var name = Console.ReadLine() ?? "";
                            Console.Write("Tipo (I ingreso / E gasto): "); var t = Console.ReadLine() ?? "E";
                            var catId = db.AddCategory(uid, name, char.ToUpperInvariant(t[0]));
                            Console.WriteLine($"Categoría creada con ID: {catId}");
                            break;

                        case "3":
                            Console.Write("UserId: "); var tuid = int.Parse(Console.ReadLine() ?? "0");
                            Console.Write("CategoryId: "); var cid = int.Parse(Console.ReadLine() ?? "0");
                            Console.Write("Monto: "); var amount = decimal.Parse(Console.ReadLine() ?? "0");
                            Console.Write("Fecha (YYYY-MM-DD): "); var date = DateTime.Parse(Console.ReadLine() ?? DateTime.Today.ToString("yyyy-MM-dd"));
                            Console.Write("Notas (opcional): "); var notes = Console.ReadLine();
                            var txnId = db.AddTransaction(tuid, cid, amount, date, string.IsNullOrWhiteSpace(notes) ? null : notes);
                            Console.WriteLine($"Transacción registrada con ID: {txnId}");
                            break;

                        case "4":
                            Console.Write("UserId: "); var ruid = int.Parse(Console.ReadLine() ?? "0");
                            Console.Write("Año (YYYY): "); var year = int.Parse(Console.ReadLine() ?? DateTime.Today.Year.ToString());
                            Console.Write("Mes (1-12): "); var month = int.Parse(Console.ReadLine() ?? DateTime.Today.Month.ToString());
                            db.GetMonthlyReport(ruid, year, month);
                            break;

                        case "0":
                            salir = true;
                            break;
                        default:
                            Console.WriteLine("Opción no válida.");
                            break;
                    }
                }
                catch (SqlException ex)
                {
                    Console.WriteLine("Error SQL: " + ex.Message);
                }
                catch (Exception ex)
                {
                    Console.WriteLine("Error: " + ex.Message);
                }
            }
        }
    }
}
