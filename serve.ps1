Param(
	[int]$Port = 5500,
	[string]$Root = (Get-Location).Path
)

$prefix = "http://localhost:$Port/"
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add($prefix)
try {
	$listener.Start()
} catch {
	Write-Error "Failed to start HttpListener. Run PowerShell as Administrator or choose a different port. $_"
	exit 1
}

Write-Host "Serving $Root at http://localhost:$Port/ (Ctrl+C to stop)"
Start-Process "http://localhost:$Port/" -ErrorAction SilentlyContinue

while ($listener.IsListening) {
	$context = $listener.GetContext()
	$request = $context.Request
	$response = $context.Response

	$relPath = $request.Url.AbsolutePath.TrimStart('/')
	if ([string]::IsNullOrEmpty($relPath)) { $relPath = 'index.html' }

	# Prevent path traversal
	$filePath = Join-Path $Root $relPath
	$filePath = [System.IO.Path]::GetFullPath($filePath)
	$rootFull = (Get-Item $Root).FullName
	if (-not $filePath.StartsWith($rootFull, [System.StringComparison]::OrdinalIgnoreCase)) {
		$response.StatusCode = 403
		$response.Close()
		continue
	}

	if (-not (Test-Path $filePath)) {
		$response.StatusCode = 404
		$buffer = [System.Text.Encoding]::UTF8.GetBytes("404 - Not Found")
		$response.ContentLength64 = $buffer.Length
		$response.OutputStream.Write($buffer,0,$buffer.Length)
		$response.Close()
		continue
	}

	$bytes = [System.IO.File]::ReadAllBytes($filePath)
	$ext = [System.IO.Path]::GetExtension($filePath).ToLower()
	$mime = switch ($ext) {
		".html" { "text/html" }
		".htm"  { "text/html" }
		".css"  { "text/css" }
		".js"   { "application/javascript" }
		".json" { "application/json" }
		".png"  { "image/png" }
		".jpg"  { "image/jpeg" }
		".jpeg" { "image/jpeg" }
		".svg"  { "image/svg+xml" }
		".gif"  { "image/gif" }
		".ico"  { "image/x-icon" }
		default  { "application/octet-stream" }
	}

	$response.ContentType = $mime
	$response.ContentLength64 = $bytes.Length
	$response.OutputStream.Write($bytes,0,$bytes.Length)
	$response.OutputStream.Close()
}
