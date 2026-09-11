Create a profile via interface.

Then run in terninal

```powershell
$origem  = "C:\Users\alison.pezzott\AppData\Local\Google\Chrome\User Data\Default"
$destino = "C:\Users\alison.pezzott\AppData\Local\Google\Chrome\User Data\Profile 2"

robocopy $origem $destino /MIR /XD "Cache" "Code Cache" "GPUCache"

```

Then open with new profile and open `chrome://settings/content/all` 
