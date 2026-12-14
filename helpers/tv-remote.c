// One connection from the controller bridge to the nested TV compositor.
// This client only sends events. It never reads the desktop keyboard or mouse.
#define _GNU_SOURCE
#include <errno.h>
#include <linux/input-event-codes.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>
#include "tv-remote-client.h"

static struct wl_display *display;
static struct wl_registry *registry;
static struct wl_seat *seat;
static struct zwp_virtual_keyboard_manager_v1 *km;
static struct zwlr_virtual_pointer_manager_v1 *pm;
static struct zwp_virtual_keyboard_v1 *keyboard;
static struct zwlr_virtual_pointer_v1 *pointer;

static void global(void *data, struct wl_registry *reg, uint32_t name,
                   const char *iface, uint32_t version) {
    (void)data; (void)version;
    if (!seat && !strcmp(iface, wl_seat_interface.name))
        seat = wl_registry_bind(reg, name, &wl_seat_interface, 1);
    if (!km && !strcmp(iface, zwp_virtual_keyboard_manager_v1_interface.name))
        km = wl_registry_bind(reg, name, &zwp_virtual_keyboard_manager_v1_interface, 1);
    if (!pm && !strcmp(iface, zwlr_virtual_pointer_manager_v1_interface.name))
        pm = wl_registry_bind(reg, name, &zwlr_virtual_pointer_manager_v1_interface, 1);
}

static void removed(void *data, struct wl_registry *reg, uint32_t name) {
    (void)data; (void)reg; (void)name;
}

static const struct wl_registry_listener listener = {global, removed};

static int set_keymap(void) {
    struct xkb_context *ctx = xkb_context_new(XKB_CONTEXT_NO_ENVIRONMENT_NAMES);
    if (!ctx) return -1;
    struct xkb_keymap *map = xkb_keymap_new_from_names(ctx, NULL, 0);
    xkb_context_unref(ctx);
    if (!map) return -1;
    char *text = xkb_keymap_get_as_string(map, XKB_KEYMAP_FORMAT_TEXT_V1);
    xkb_keymap_unref(map);
    if (!text) return -1;
    size_t len = strlen(text) + 1;
    int fd = memfd_create("tv-remote-keymap", MFD_CLOEXEC);
    int ok = fd >= 0 && write(fd, text, len) == (ssize_t)len && lseek(fd, 0, SEEK_SET) == 0;
    free(text);
    if (ok)
        zwp_virtual_keyboard_v1_keymap(keyboard, WL_KEYBOARD_KEYMAP_FORMAT_XKB_V1, fd, len);
    if (fd >= 0) close(fd);
    return ok ? 0 : -1;
}

void remote_close(void) {
    if (keyboard) zwp_virtual_keyboard_v1_destroy(keyboard);
    if (pointer) zwlr_virtual_pointer_v1_destroy(pointer);
    if (km) zwp_virtual_keyboard_manager_v1_destroy(km);
    if (pm) zwlr_virtual_pointer_manager_v1_destroy(pm);
    if (seat) wl_seat_destroy(seat);
    if (registry) wl_registry_destroy(registry);
    if (display) {
        wl_display_flush(display);
        wl_display_disconnect(display);
    }
    keyboard = NULL; pointer = NULL; km = NULL; pm = NULL;
    seat = NULL; registry = NULL; display = NULL;
}

// Return a pollable fd or a negative startup error.
int remote_open(void) {
    display = wl_display_connect(NULL);
    if (!display) return -1;
    registry = wl_display_get_registry(display);
    wl_registry_add_listener(registry, &listener, NULL);
    if (wl_display_roundtrip(display) < 0) return -1;
    if (!seat || !km || !pm) return -2;
    keyboard = zwp_virtual_keyboard_manager_v1_create_virtual_keyboard(km, seat);
    pointer = zwlr_virtual_pointer_manager_v1_create_virtual_pointer(pm, seat);
    if (!keyboard || !pointer || set_keymap() < 0) return -3;
    if (wl_display_roundtrip(display) < 0) return -4;
    return wl_display_get_fd(display);
}

int remote_dispatch(void) {
    return wl_display_dispatch(display);
}

int remote_event(int type, int code, int value) {
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    uint32_t ms = now.tv_sec * 1000ULL + now.tv_nsec / 1000000;
    if (type == EV_KEY && code < BTN_MISC) {
        zwp_virtual_keyboard_v1_key(keyboard, ms, code, value);
    } else {
        if (type == EV_KEY)
            zwlr_virtual_pointer_v1_button(pointer, ms, code, value);
        else if (type == EV_REL && (code == REL_X || code == REL_Y))
            zwlr_virtual_pointer_v1_motion(pointer, ms, wl_fixed_from_int(code == REL_X ? value : 0),
                                                      wl_fixed_from_int(code == REL_Y ? value : 0));
        else if (type == EV_REL && (code == REL_WHEEL || code == REL_HWHEEL)) {
            int steps = code == REL_WHEEL ? -value : value;
            zwlr_virtual_pointer_v1_axis_source(pointer, WL_POINTER_AXIS_SOURCE_WHEEL);
            zwlr_virtual_pointer_v1_axis_discrete(pointer, ms,
                code == REL_WHEEL ? WL_POINTER_AXIS_VERTICAL_SCROLL : WL_POINTER_AXIS_HORIZONTAL_SCROLL,
                wl_fixed_from_int(steps * 10), steps);
        } else return -1;
        zwlr_virtual_pointer_v1_frame(pointer);
    }
    return wl_display_flush(display) < 0 && errno != EAGAIN ? -1 : 0;
}
