# Session-only paths for this project; does not change the user's global PATH.
$projectDir = Split-Path -Parent $PSScriptRoot
$env:JAVA_HOME = 'C:\Users\therm\AppData\Local\Programs\Eclipse Adoptium\jdk-17'
$env:ANDROID_HOME = 'C:\Users\therm\AppData\Local\Android\Sdk'
$env:ANDROID_USER_HOME = Join-Path $projectDir '.android-user'
$env:ANDROID_AVD_HOME = Join-Path $env:ANDROID_USER_HOME 'avd'
$env:PUB_CACHE = Join-Path $projectDir '.tools\pub-cache'
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$env:DART_SUPPRESS_ANALYTICS = 'true'
$env:GIT_SSL_BACKEND = 'schannel'
# Use Windows' trusted root certificates for Java HTTPS requests in this environment.
$env:JAVA_TOOL_OPTIONS = '-Djavax.net.ssl.trustStoreType=Windows-ROOT -Djavax.net.ssl.trustStore=NONE'
$env:GIT_CONFIG_COUNT = '1'
$env:GIT_CONFIG_KEY_0 = 'safe.directory'
$env:GIT_CONFIG_VALUE_0 = (Join-Path $projectDir '.tools\flutter').Replace('\', '/')
$env:PATH = "$env:JAVA_HOME\bin;$(Join-Path $projectDir '.tools\flutter\bin');$(Join-Path $projectDir '.tools\flutter\bin\mingit\cmd');$env:ANDROID_HOME\platform-tools;$env:PATH"
