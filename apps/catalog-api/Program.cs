var builder = WebApplication.CreateBuilder(args);
builder.WebHost.UseUrls($"http://0.0.0.0:{Environment.GetEnvironmentVariable("PORT") ?? "8080"}");
builder.Logging.ClearProviders().AddJsonConsole();

var metrics = new HttpMetrics();
var app = builder.Build();

// Routing first so the metrics middleware can read the matched route template
app.UseRouting();
app.UseHttpMetrics(metrics);

// Probes + metrics
app.MapGet("/healthz", () => Results.Ok(new { status = "ok" }));
app.MapGet("/readyz", () => Results.Ok(new { status = "ready" }));
app.MapGet("/metrics", () => Results.Text(metrics.Render(), "text/plain; version=0.0.4"));

// Demo data
var products = new List<Product>
{
    new(1, "Mechanical keyboard", 75.00m),
    new(2, "USB-C hub", 32.50m),
    new(3, "27\" monitor", 219.99m),
};

app.MapGet("/api/products", () => products);

app.MapGet("/api/products/{id:int}", (int id) =>
    products.FirstOrDefault(p => p.Id == id) is { } product
        ? Results.Ok(product)
        : Results.NotFound(new { error = "product not found" }));

app.Run();

public record Product(int Id, string Name, decimal Price);
