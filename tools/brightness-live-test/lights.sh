# shellcheck shell=bash
# run.sh's fake lights: a panel at half, a keyboard backlight at 1 of 2, and
# one external monitor (the nested output) at 60 % behind a fake ddcutil.

panel=$rt/sys/class/backlight/intel_backlight
kbd=$rt/sys/class/leds/tpacpi::kbd_backlight
mkdir -p "$panel" "$kbd" "$rt/fakebin"
echo 12000 >"$panel/brightness"
echo 12000 >"$panel/actual_brightness"
echo 24000 >"$panel/max_brightness"
echo 1 >"$kbd/brightness"
echo 2 >"$kbd/max_brightness"
echo 60 >"$rt/ddc.value"
: >"$rt/ddc.log"
cat >"$rt/fakebin/ddcutil" <<SH
#!/bin/sh
echo "\$*" >>"$rt/ddc.log"
case "\$*" in
"detect --brief") printf 'Display 1\n   I2C bus:  /dev/i2c-99\n   DRM connector: card1-WAYLAND-1\n' ;;
"--bus 99 getvcp 10 --brief") echo "VCP 10 C \$(cat "$rt/ddc.value") 100" ;;
"--bus 99 setvcp 10 "*) echo "\$5" >"$rt/ddc.value" ;;
*) exit 1 ;;
esac
SH
cat >"$rt/fakebin/brightnessctl" <<SH
#!/bin/sh
echo "brightnessctl \$*" >>"$rt/ddc.log"
exit 1
SH
chmod +x "$rt/fakebin/ddcutil" "$rt/fakebin/brightnessctl"
export SPECTRA_SYSFS=$rt/sys PATH=$rt/fakebin:$PATH
# Never the real ones: they write to monitors and backlights.
for c in ddcutil brightnessctl; do
    [ "$(command -v "$c")" = "$rt/fakebin/$c" ] || {
        echo "brightness-live: $c is not the fake; refusing to start" >&2
        exit 1
    }
done
