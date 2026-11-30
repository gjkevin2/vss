$ip = "a.158742.xyz"
 
Write-Host "`n===== 1. 丢包与 RTT（200 包）=====" -ForegroundColor Cyan
ping.exe -n 200 $ip
 
Write-Host "`n===== 2. 路由 =====" -ForegroundColor Cyan
tracert.exe -d -h 20 -w 1000 $ip
 
Write-Host "`n===== 3. TCP 建连稳定性（50 次）=====" -ForegroundColor Cyan
$ok = 0; $fail = 0; $t = @()
1..50 | ForEach-Object {
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $c  = New-Object Net.Sockets.TcpClient
  try   { $c.Connect($ip, 22); $sw.Stop(); $ok++; $t += $sw.Elapsed.TotalMilliseconds }
  catch { $fail++ }
  finally { $c.Close() }
}
"TCP 成功 $ok / 失败 $fail"
if ($t.Count) {
  $min = ($t | Measure-Object -Minimum).Minimum
  $max = ($t | Measure-Object -Maximum).Maximum
  $avg = ($t | Measure-Object -Average).Average
  "RTT min={0:N0} max={1:N0} avg={2:N0} jitter={3:N0} ms" -f $min,$max,$avg,($max-$min)
}