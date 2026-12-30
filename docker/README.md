# Tinydroid Docker image

Android 11 runtime (Tinydroid v0.11.5) packaged for debug-APK smoke tests:
install, launch, screenshot, logcat, ADB. No Google Play Services, so no
FCM, Play Billing, or Google Sign-In; those still need a real device.

## The one requirement: host /dev/full

Tinydroid enforces one device per computer by locking the host's
`/dev/full` node and checking in `/proc/self/mountinfo` that it really is
the host devtmpfs node. A container must get that exact node:

    -v /dev/full:/dev/full

Without it Tinydroid exits with code 3. This works on a real Linux host
or VM. It does not work inside an ordinary CI container or
Docker-in-Docker, where /dev/full is the container's own node, unless
the runner passes the host node through (below).

## Build

    docker build -t tinydroid:0.11.5 .

Slim variant without Chromium/WebView (much smaller):

    docker build --build-arg WITH_CHROMIUM=0 -t tinydroid:0.11.5-slim .

## Run on a host

Headless smoke test, screenshot into ./out:

    docker run --rm -v /dev/full:/dev/full -v "$PWD:/work" \
      -e APP_PACKAGE=com.example.app tinydroid:0.11.5 smoke /work/app-debug.apk /work/out

With network for the app, bigger screen, Indonesian locale:

    docker run --rm -v /dev/full:/dev/full -v "$PWD:/work" \
      -e NET=1 -e SIZE=1080x1920 -e DPI=420 -e LOCALE=id-ID \
      -e APP_PACKAGE=com.example.app tinydroid:0.11.5 smoke /work/app-debug.apk /work/out

Interactive screen + ADB. Publish on 127.0.0.1 only; ADB has no auth:

    docker run --rm -v /dev/full:/dev/full -v "$PWD:/work" \
      -p 127.0.0.1:8080:8080 -p 127.0.0.1:5555:5555 \
      tinydroid:0.11.5 serve /work/app-debug.apk
    # screen: http://localhost:8080
    adb connect localhost:5555 && adb logcat

Android TV form factor: add `-e TV=1`.

Custom script (release commands: wait, tap, swipe, key, text, rotate,
shot, mem; tap/text only work on debuggable apps):

    -e SCRIPT='wait 8000; tap 540 1200; wait 2000; shot /work/out/tapped.png; mem'

Telemetry is off by default (`--no-stats`); set TINYDROID_STATS=1 to
re-enable it.

## GitLab pipeline

The job image is this image. The runner must mount the host node into
job containers. In the runner's config.toml:

    [[runners]]
      executor = "docker"
      [runners.docker]
        image = "tinydroid:0.11.5"
        volumes = ["/cache", "/dev/full:/dev/full"]

Then a job is just:

    android-smoke:
      image: tinydroid:0.11.5
      script:
        - tinydroid-entrypoint smoke "$CI_PROJECT_DIR/app-debug.apk" "$CI_PROJECT_DIR/out"
      artifacts:
        when: always
        paths: [out/]

Notes:

- One Tinydroid per host at a time. Two smoke jobs on the same runner
  host collide on the /dev/full lock; the second exits with code 3.
  Give the runner `concurrent = 1` for these jobs, or a dedicated
  runner/tag, or retry on exit 3.
- Docker-in-Docker does not help: the dind daemon's /dev/full is not
  the host node. Use the docker executor with the volume above, or a
  shell executor on a VM that runs `docker run -v /dev/full:/dev/full`.
- Push the image to the project/group container registry so runners can
  pull it; building it in every pipeline also works but wastes minutes
  on Chromium.

## Limits (from Tinydroid itself)

Android 11/API 30 only. No Play Services/Store, camera, microphone,
location, sensors, Bluetooth, NFC. One app at a time, nothing runs in
the background. Automation only for debuggable apps; release APKs can be
opened and screenshotted but not driven. Native code must include
arm64-v8a. Experimental upstream; a failure here is a lead, not proof of
an app bug.

License: PolyForm Noncommercial + solo-developer exception. Company use
needs a paid license from the author.
