using System.Collections.Concurrent;
using System.Diagnostics;
using System.Globalization;
using System.Text;

/// <summary>
/// Minimal, dependency-free Prometheus exposition for RED metrics.
/// Exposes http_request_duration_seconds (histogram) with method/route/status labels,
/// matching the metric emitted by orders-api so one Grafana dashboard covers both services.
/// </summary>
public sealed class HttpMetrics
{
    private static readonly double[] Buckets = { 0.01, 0.05, 0.1, 0.25, 0.5, 1, 2.5 };
    private readonly ConcurrentDictionary<(string Method, string Route, string Status), Series> _series = new();

    private sealed class Series
    {
        public readonly long[] BucketCounts = new long[Buckets.Length];
        public long Count;
        public double Sum;
        public readonly object Lock = new();
    }

    public void Observe(string method, string route, int status, double seconds)
    {
        var s = _series.GetOrAdd((method, route, status.ToString(CultureInfo.InvariantCulture)), _ => new Series());
        lock (s.Lock)
        {
            for (var i = 0; i < Buckets.Length; i++)
                if (seconds <= Buckets[i]) s.BucketCounts[i]++;
            s.Count++;
            s.Sum += seconds;
        }
    }

    public string Render()
    {
        var sb = new StringBuilder();
        sb.AppendLine("# HELP http_request_duration_seconds HTTP request duration in seconds");
        sb.AppendLine("# TYPE http_request_duration_seconds histogram");
        foreach (var ((method, route, status), s) in _series)
        {
            var labels = $"method=\"{method}\",route=\"{route}\",status=\"{status}\"";
            lock (s.Lock)
            {
                for (var i = 0; i < Buckets.Length; i++)
                    sb.Append("http_request_duration_seconds_bucket{").Append(labels)
                      .Append(",le=\"").Append(Buckets[i].ToString(CultureInfo.InvariantCulture)).Append("\"} ")
                      .Append(s.BucketCounts[i]).Append('\n');
                sb.Append("http_request_duration_seconds_bucket{").Append(labels).Append(",le=\"+Inf\"} ").Append(s.Count).Append('\n');
                sb.Append("http_request_duration_seconds_sum{").Append(labels).Append("} ")
                  .Append(s.Sum.ToString(CultureInfo.InvariantCulture)).Append('\n');
                sb.Append("http_request_duration_seconds_count{").Append(labels).Append("} ").Append(s.Count).Append('\n');
            }
        }
        return sb.ToString();
    }
}

public static class HttpMetricsExtensions
{
    public static IApplicationBuilder UseHttpMetrics(this IApplicationBuilder app, HttpMetrics metrics) =>
        app.Use(async (ctx, next) =>
        {
            var sw = Stopwatch.StartNew();
            await next();
            sw.Stop();
            var route = (ctx.GetEndpoint() as RouteEndpoint)?.RoutePattern.RawText ?? "unmatched";
            metrics.Observe(ctx.Request.Method, route, ctx.Response.StatusCode, sw.Elapsed.TotalSeconds);
        });
}
