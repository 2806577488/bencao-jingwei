@echo off
chcp 65001 >nul
setlocal
pushd "%~dp0"
set "WEB="
rem Project layout: the source web\ folder has no compiled app. Prefer build\web.
if exist "build\web\flutter_bootstrap.js" set "WEB=build\web"
if defined WEB goto web_ready
rem Release layout: the packaged web\ folder already contains the built app.
if exist "web\flutter_bootstrap.js" set "WEB=web"
if defined WEB goto web_ready

echo [错误] 未找到已构建的网页文件 ^(build\web 或发布包中的 web^)。
  echo 请先在项目根目录运行 flutter build web --release --no-web-resources-cdn
  pause
  popd
  exit /b 1

:web_ready

set "DART="
if exist "C:\tools\flutter\bin\cache\dart-sdk\bin\dart.exe" set "DART=C:\tools\flutter\bin\cache\dart-sdk\bin\dart.exe"
if defined DART goto run
if exist "tool\dart-sdk\bin\dart.exe" set "DART=tool\dart-sdk\bin\dart.exe"
if defined DART goto run
where dart >nul 2>nul
if %errorlevel%==0 set "DART=dart"
if defined DART goto run

echo [错误] 未找到 Dart SDK。请安装 Flutter/Dart，或把 dart.exe 加入 PATH。
echo 也可以直接双击本机 Flutter 安装目录下的 dart.exe 来运行 tool\serve.dart。
pause
popd
exit /b 1

:run
echo 正在启动「本草经纬」...
echo 仅监听本机 127.0.0.1；数据保存在浏览器本地存储中，关闭本窗口即停止服务。
set "OPENFLAG=--open"
if defined BECAO_NO_OPEN set "OPENFLAG="
"%DART%" "tool\serve.dart" "%WEB%" 8765 %OPENFLAG%
if errorlevel 1 pause
popd
