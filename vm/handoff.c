// Four small things QEMU's window does not do by itself. denchu.sh builds this file and preloads it into QEMU.
//
//   1. Ctrl+Alt+G minimises the VM, which gives the keyboard back to the real desktop. QEMU's own Ctrl+Alt+G lives in
//      its menu bar and is dead whenever that is hidden.
//   2. In full screen the pointer is confined to the VM. KWin keeps Super+drag for itself unless a window has confined
//      the pointer, so without this Super+drag never reaches the windows inside the VM.
//   3. The picture is drawn at the monitor's real refresh rate. GTK 3 never finds out the rate of a window drawn with
//      OpenGL on Wayland and falls back to 60 Hz, whatever the monitor and the VM are doing.
//   4. If the window stops responding, what it was stuck on is written to build/freeze.log.

#define _GNU_SOURCE
#include <dlfcn.h>
#include <execinfo.h>
#include <fcntl.h>
#include <pthread.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdio.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#include <gdk/gdkwayland.h>
#include <gtk/gtk.h>

#include "pointer-constraints.h"

// ---------------------------------------------------------------- 2. confining the pointer

static struct zwp_pointer_constraints_v1 *constraints;
static struct zwp_confined_pointer_v1 *confined;

static void on_global(void *data, struct wl_registry *registry, uint32_t name, const char *interface, uint32_t version) {
    if (strcmp(interface, zwp_pointer_constraints_v1_interface.name) == 0)
        constraints = wl_registry_bind(registry, name, &zwp_pointer_constraints_v1_interface, 1);
}

static void on_global_remove(void *data, struct wl_registry *registry, uint32_t name) {}

static const struct wl_registry_listener registry_listener = {on_global, on_global_remove};

// Ask the compositor for its pointer-constraints object, on a queue of our own so GTK's events are left alone.
static void find_constraints(struct wl_display *display) {
    static gboolean asked = FALSE;
    if (asked) return;
    asked = TRUE;

    struct wl_event_queue *queue = wl_display_create_queue(display);
    struct wl_display *wrapper = wl_proxy_create_wrapper(display);
    wl_proxy_set_queue((struct wl_proxy *)wrapper, queue);
    struct wl_registry *registry = wl_display_get_registry(wrapper);
    wl_proxy_wrapper_destroy(wrapper);

    wl_registry_add_listener(registry, &registry_listener, NULL);
    wl_display_roundtrip_queue(display, queue);
}

static void confine(GdkWindow *window) {
    GdkDisplay *display = gdk_window_get_display(window);
    if (confined || !GDK_IS_WAYLAND_DISPLAY(display)) return;

    find_constraints(gdk_wayland_display_get_wl_display(display));
    GdkDevice *mouse = gdk_seat_get_pointer(gdk_display_get_default_seat(display));
    struct wl_pointer *pointer = gdk_wayland_device_get_wl_pointer(mouse);
    struct wl_surface *surface = gdk_wayland_window_get_wl_surface(window);
    if (!constraints || !pointer || !surface) return;

    confined = zwp_pointer_constraints_v1_confine_pointer(
        constraints, surface, pointer, NULL, ZWP_POINTER_CONSTRAINTS_V1_LIFETIME_PERSISTENT);
}

static void release(void) {
    if (!confined) return;
    zwp_confined_pointer_v1_destroy(confined);
    confined = NULL;
}

// Checked after every frame, because the pointer may only turn up some time after the window has become full screen.
static void update_confinement(GdkWindow *window) {
    GdkWindowState needed = GDK_WINDOW_STATE_FULLSCREEN | GDK_WINDOW_STATE_FOCUSED;
    if ((gdk_window_get_state(window) & needed) == needed) confine(window);
    else release();
}

static gboolean on_window_state(GtkWidget *widget, GdkEventWindowState *event, gpointer data) {
    update_confinement(event->window);
    return FALSE;
}

// ---------------------------------------------------------------- 3. the real refresh rate

// GTK's own record of one drawn frame. It has public getters but no setters.
struct frame_record {
    guint reference_count;
    gint64 frame_counter, cookie, frame_time, smoothed_frame_time, drawn_time, presentation_time, refresh_interval;
};

// After every frame, fill in the two values that GTK would otherwise have learned from the compositor.
static void on_frame_drawn(GdkFrameClock *clock, GdkWindow *window) {
    update_confinement(window);

    GdkFrameTimings *timings = gdk_frame_clock_get_current_timings(clock);
    GdkMonitor *monitor = gdk_display_get_monitor_at_window(gdk_window_get_display(window), window);
    int millihertz = monitor ? gdk_monitor_get_refresh_rate(monitor) : 0;
    if (!timings || millihertz <= 60000) return;

    struct frame_record *record = (struct frame_record *)timings;
    struct frame_record before = *record;
    record->refresh_interval = 1000000000 / millihertz;   // in microseconds
    record->presentation_time = record->frame_time;

    // if GTK does not read back what we wrote, its records are laid out differently from what we think: undo
    if (gdk_frame_timings_get_refresh_interval(timings) != record->refresh_interval
        || gdk_frame_timings_get_presentation_time(timings) != gdk_frame_timings_get_frame_time(timings))
        *record = before;
}

static void on_realize(GtkWidget *widget, gpointer data) {
    GdkWindow *window = gtk_widget_get_window(widget);
    g_signal_connect(gdk_window_get_frame_clock(window), "after-paint", G_CALLBACK(on_frame_drawn), window);
}

// ---------------------------------------------------------------- 4. noticing a freeze

static pthread_t main_thread;
static atomic_long last_answer;

static long seconds_now(void) {
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    return now.tv_sec;
}

// Runs on the main thread, in the middle of whatever it is stuck on.
static void write_backtrace(int signal_number) {
    void *frames[64];
    int log = open("build/freeze.log", O_WRONLY | O_CREAT | O_APPEND, 0644);
    if (log < 0) return;
    backtrace_symbols_fd(frames, backtrace(frames, 64), log);
    close(log);
}

static gboolean answer(gpointer data) {
    last_answer = seconds_now();
    return G_SOURCE_REMOVE;
}

static void log_line(const char *text, long seconds) {
    FILE *log = fopen("build/freeze.log", "a");
    if (!log) return;
    time_t now = time(NULL);
    char when[32];
    strftime(when, sizeof when, "%F %T", localtime(&now));
    fprintf(log, "\n%s  %s (%ld s)\n", when, text, seconds);
    fclose(log);
}

// Asks the main loop for a sign of life every second.
static void *watch(void *data) {
    long frozen_since = 0;
    for (;;) {
        g_idle_add_full(G_PRIORITY_HIGH, answer, NULL, NULL);
        sleep(1);
        long silent = seconds_now() - last_answer;
        if (silent >= 4 && !frozen_since) {
            frozen_since = last_answer;
            log_line("the window stopped responding", silent);
            pthread_kill(main_thread, SIGUSR2);
        } else if (silent < 2 && frozen_since) {
            log_line("it is back", seconds_now() - frozen_since);
            frozen_since = 0;
        }
    }
    return NULL;
}

static void start_watching(void) {
    void *warm_up[1];
    backtrace(warm_up, 1);   // the first call loads a library, which is not safe inside a signal handler
    signal(SIGUSR2, write_backtrace);
    main_thread = pthread_self();
    last_answer = seconds_now();
    pthread_t watcher;
    pthread_create(&watcher, NULL, watch, NULL);
    pthread_detach(watcher);
}

// ---------------------------------------------------------------- 1. Ctrl+Alt+G

static gboolean hand_back(GtkAccelGroup *group, GObject *window, guint key, GdkModifierType modifiers, gpointer data) {
    release();
    if (GTK_IS_WINDOW(window)) gtk_window_iconify(GTK_WINDOW(window));
    return TRUE;
}

// QEMU calls this while it sets up its window. When it registers its full-screen key we add ours beside it.
void gtk_accel_group_connect(GtkAccelGroup *group, guint key, GdkModifierType modifiers, GtkAccelFlags flags, GClosure *closure) {
    static void (*original)(GtkAccelGroup *, guint, GdkModifierType, GtkAccelFlags, GClosure *);
    if (!original) original = dlsym(RTLD_NEXT, "gtk_accel_group_connect");
    original(group, key, modifiers, flags, closure);
    if (key == GDK_KEY_f) original(group, GDK_KEY_g, modifiers, flags, g_cclosure_new(G_CALLBACK(hand_back), NULL, NULL));
}

void gtk_window_add_accel_group(GtkWindow *window, GtkAccelGroup *group) {
    static void (*original)(GtkWindow *, GtkAccelGroup *);
    if (!original) original = dlsym(RTLD_NEXT, "gtk_window_add_accel_group");
    original(window, group);
    g_signal_connect(window, "window-state-event", G_CALLBACK(on_window_state), NULL);
    if (gtk_widget_get_realized(GTK_WIDGET(window))) on_realize(GTK_WIDGET(window), NULL);
    else g_signal_connect(window, "realize", G_CALLBACK(on_realize), NULL);
    start_watching();
}
