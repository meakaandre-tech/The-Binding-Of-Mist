#!/bin/sh
# Use Wayland directly when it is there.
if [ -n "$WAYLAND_DISPLAY" ]; then
	exec /usr/lib/binding-of-mist/binding-of-mist.x86_64 --display-driver wayland "$@"
fi
exec /usr/lib/binding-of-mist/binding-of-mist.x86_64 "$@"
