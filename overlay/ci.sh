#!/usr/bin/env bash
# Crea el proyecto Flutter y copia el código (se ejecuta desde la raíz del repositorio)
set -e
# Espejo de Maven Central de Google: evita el error 429 "Too Many Requests" de repo.maven.apache.org en GitHub Actions
mkdir -p ~/.gradle/init.d
cat > ~/.gradle/init.d/mirror.gradle <<'GRADLE'
// El espejo se añade solo a nivel de settings (plugins y dependencias). Las versiones nuevas de Flutter
// prohíben repositorios a nivel de proyecto (FAIL_ON_PROJECT_REPOS) y eso rompía el build.
def mirror = 'https://maven-central.storage-download.googleapis.com/maven2/'
beforeSettings { settings ->
    settings.pluginManagement.repositories {
        def r = maven { url mirror }
        remove(r)
        add(0, r)
    }
    settings.dependencyResolutionManagement.repositories {
        def r = maven { url mirror }
        remove(r)
        add(0, r)
    }
}
GRADLE
flutter create --org com.focuspet --project-name focuspet --platforms android app
cd app
# firma fija: así la app se actualiza encima sin perder los datos (accesorios, monedas...)
mkdir -p ~/.android && cp ../overlay/debug.keystore ~/.android/debug.keystore
flutter pub add shared_preferences
cp ../overlay/lib/*.dart lib/
K=android/app/src/main/kotlin/com/focuspet/focuspet
mkdir -p $K android/app/src/main/res/xml android/app/src/main/res/values
cp ../overlay/kotlin/*.kt $K/
cp ../overlay/res/xml/*.xml android/app/src/main/res/xml/
cp ../overlay/res/values/*.xml android/app/src/main/res/values/
mkdir -p android/app/src/main/res/drawable android/app/src/main/res/mipmap-anydpi-v26
cp ../overlay/res/drawable/*.xml android/app/src/main/res/drawable/
mkdir -p android/app/src/main/res/drawable-nodpi
cp ../overlay/res/drawable-nodpi/*.png android/app/src/main/res/drawable-nodpi/
cp ../overlay/res/mipmap-anydpi-v26/*.xml android/app/src/main/res/mipmap-anydpi-v26/
for d in mdpi hdpi xhdpi xxhdpi xxxhdpi; do
  mkdir -p android/app/src/main/res/mipmap-$d
  cp ../overlay/res/mipmap-$d/ic_launcher.png android/app/src/main/res/mipmap-$d/
done
python3 - <<'PY'
p = 'android/app/src/main/AndroidManifest.xml'
m = open(p).read()
s = open('../overlay/service.xml').read()
perms = ('<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />\n'
         '    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />\n'
         '    <uses-permission android:name="android.permission.VIBRATE" />\n'
         '    <uses-permission android:name="android.permission.QUERY_ALL_PACKAGES" />\n'
         '    <uses-permission android:name="android.permission.ACCESS_NOTIFICATION_POLICY" />\n'
         '    <uses-permission android:name="android.permission.WAKE_LOCK" />\n'
         '    <uses-permission android:name="android.permission.FOREGROUND_SERVICE" />\n'
         '    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_SPECIAL_USE" />\n'
         '    <uses-permission android:name="android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS" />\n'
         '    ')
q = ('<intent>\n            <action android:name="android.intent.action.MAIN" />\n'
     '            <category android:name="android.intent.category.LAUNCHER" />\n        </intent>\n        '
     '<intent>\n            <action android:name="android.intent.action.MAIN" />\n'
     '            <category android:name="android.intent.category.HOME" />\n        </intent>\n        ')
m = m.replace('android:label="focuspet"', 'android:label="FOKUS ON!"')
m = m.replace('|density|uiMode"', '|density|uiMode|navigation|colorMode|mcc|mnc|touchscreen"')
if 'BlockerService' not in m:
    m = m.replace('<application', perms + '<application', 1)
    m = m.replace('</application>', s + '    </application>')
    if '<queries>' in m:
        m = m.replace('<queries>', '<queries>\n        ' + q, 1)
    else:
        m = m.replace('</manifest>', '    <queries>\n        ' + q + '</queries>\n</manifest>')
    open(p, 'w').write(m)
else:
    open(p, 'w').write(m)
PY
