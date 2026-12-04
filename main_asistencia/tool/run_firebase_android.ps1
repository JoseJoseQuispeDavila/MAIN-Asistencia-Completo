param(
  [string]$Config = "$PSScriptRoot/../android/app/google-services.json",
  [string]$Device = 'emulator-5554'
)
$ErrorActionPreference = 'Stop'
$firebase = Get-Content -LiteralPath $Config -Raw -Encoding utf8 | ConvertFrom-Json
$clients = @($firebase.client | Where-Object {
  $_.client_info.android_client_info.package_name -eq 'pe.mainasistencia.main_asistencia'
})
if ($clients.Count -ne 1) {
  throw 'Registra en Firebase la app Android pe.mainasistencia.main_asistencia y descarga su configuración.'
}
$client = $clients[0]
$project = $firebase.project_info.project_id
$app = $client.client_info.mobilesdk_app_id
$key = $client.api_key[0].current_key
$sender = $firebase.project_info.project_number
if (!$project -or !$app -or !$key -or !$sender) {
  throw 'El archivo google-services.json está incompleto.'
}
Push-Location (Join-Path $PSScriptRoot '..')
try {
  flutter run -d $Device "--dart-define=FIREBASE_PROJECT_ID=$project" `
    "--dart-define=FIREBASE_APP_ID=$app" "--dart-define=FIREBASE_API_KEY=$key" `
    "--dart-define=FIREBASE_SENDER_ID=$sender"
  if ($LASTEXITCODE) { throw 'Flutter no pudo ejecutar la aplicación.' }
} finally {
  Pop-Location
}