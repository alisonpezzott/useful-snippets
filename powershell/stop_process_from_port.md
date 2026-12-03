Discover the Process ID

```ps1
Get-NetTCPConnection -LocalPort <PORT> -State Listen |
  Select-Object LocalPort, OwningProcess
```

Check process by the ID

```ps1
Get-Process -Id <PID>
```

Stop the process

```ps1
Stop-Process -Id <PID>
```
