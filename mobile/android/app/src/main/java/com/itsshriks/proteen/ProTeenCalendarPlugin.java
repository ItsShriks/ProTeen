package com.itsshriks.proteen;

import android.Manifest;
import android.content.ContentProviderOperation;
import android.content.ContentResolver;
import android.content.ContentUris;
import android.content.ContentValues;
import android.database.Cursor;
import android.net.Uri;
import android.provider.CalendarContract;
import android.provider.CalendarContract.Calendars;
import android.provider.CalendarContract.Events;
import android.provider.CalendarContract.Reminders;
import com.getcapacitor.JSArray;
import com.getcapacitor.JSObject;
import com.getcapacitor.PermissionState;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;
import com.getcapacitor.annotation.Permission;
import com.getcapacitor.annotation.PermissionCallback;
import java.util.ArrayList;
import java.util.TimeZone;
import org.json.JSONObject;

/**
 * Puts planned meals in a calendar, and the shopping list in a calendar event with a reminder
 * (Android has no reminders app that every phone shares).
 * Only events that ProTeen added itself are ever changed or removed.
 */
@CapacitorPlugin(
    name = "ProTeenCalendar",
    permissions = @Permission(
        alias = "calendar",
        strings = { Manifest.permission.READ_CALENDAR, Manifest.permission.WRITE_CALENDAR }
    )
)
public class ProTeenCalendarPlugin extends Plugin {

    private static final String ACCOUNT = "ProTeen";
    // The last line of an event's notes tells ProTeen's own events apart
    private static final String MEAL_FOOTER = "Added by ProTeen";
    private static final String SHOPPING_FOOTER = "ProTeen shopping list ";

    private interface Work {
        JSObject run() throws Exception;
    }

    /** Calendars the user can add to, apart from ProTeen's own: [{id, title, account}] */
    @PluginMethod
    public void calendars(PluginCall call) {
        withAccess(call);
    }

    /**
     * {from, to, calendar, events: [{title, notes, start, end}]}, all times in milliseconds since 1970.
     * An empty calendar id means ProTeen's own calendar.
     */
    @PluginMethod
    public void replaceEvents(PluginCall call) {
        withAccess(call);
    }

    /** {week, items: [{title, notes}], due} */
    @PluginMethod
    public void syncShopping(PluginCall call) {
        withAccess(call);
    }

    private void withAccess(PluginCall call) {
        if (getPermissionState("calendar") == PermissionState.GRANTED) {
            start(call);
        } else {
            requestPermissionForAlias("calendar", call, "onPermission");
        }
    }

    @PermissionCallback
    private void onPermission(PluginCall call) {
        if (getPermissionState("calendar") == PermissionState.GRANTED) {
            start(call);
        } else {
            call.reject("Calendar access is off. Turn it on in Settings > Apps > ProTeen > Permissions.", "DENIED");
        }
    }

    private void start(PluginCall call) {
        switch (call.getMethodName()) {
            case "calendars" -> run(call, this::listCalendars);
            case "replaceEvents" -> run(call, () -> replaceMeals(call));
            case "syncShopping" -> run(call, () -> replaceShopping(call));
            default -> call.unimplemented();
        }
    }

    private void run(PluginCall call, Work work) {
        execute(() -> {
            try {
                call.resolve(work.run());
            } catch (Exception e) {
                call.reject(e.getMessage() != null ? e.getMessage() : "The calendar could not be updated", e);
            }
        });
    }

    private JSObject listCalendars() {
        JSArray list = new JSArray();
        try (
            Cursor cursor = resolver().query(
                Calendars.CONTENT_URI,
                new String[] { Calendars._ID, Calendars.CALENDAR_DISPLAY_NAME, Calendars.ACCOUNT_NAME },
                Calendars.CALENDAR_ACCESS_LEVEL + " >= ? AND NOT (" + Calendars.ACCOUNT_NAME + " = ? AND " +
                    Calendars.ACCOUNT_TYPE + " = ?)",
                new String[] { "" + Calendars.CAL_ACCESS_CONTRIBUTOR, ACCOUNT, CalendarContract.ACCOUNT_TYPE_LOCAL },
                Calendars.ACCOUNT_NAME + ", " + Calendars.CALENDAR_DISPLAY_NAME
            )
        ) {
            while (cursor != null && cursor.moveToNext()) {
                JSObject calendar = new JSObject();
                calendar.put("id", cursor.getString(0));
                calendar.put("title", cursor.getString(1));
                calendar.put("account", cursor.getString(2));
                list.put(calendar);
            }
        }
        JSObject result = new JSObject();
        result.put("calendars", list);
        return result;
    }

    private JSObject replaceMeals(PluginCall call) throws Exception {
        JSArray events = call.getArray("events");
        // Read as double: large numbers from JavaScript don't always arrive as long
        double from = call.getData().optDouble("from"), to = call.getData().optDouble("to");
        if (events == null || !(to > from)) throw new IllegalArgumentException("Invalid calendar data");

        ArrayList<ContentProviderOperation> changes = new ArrayList<>();
        // Look in every calendar, so the week moves when another calendar is chosen
        deleteEvents(
            changes,
            Events.DESCRIPTION + " LIKE ? AND " + Events.DTSTART + " >= ? AND " + Events.DTSTART + " < ?",
            "%" + MEAL_FOOTER, "" + (long) from, "" + (long) to
        );
        if (events.length() > 0) {
            String chosen = call.getString("calendar", "");
            boolean own = chosen.isEmpty();
            long calendarId = own ? ownCalendar() : Long.parseLong(chosen);
            if (!own && !exists(calendarId)) {
                throw new IllegalStateException("That calendar isn't available any more. Choose another one.");
            }
            for (int i = 0; i < events.length(); i++) {
                JSONObject event = events.getJSONObject(i);
                changes.add(
                    insert(
                        own, calendarId, event.getString("title"), event.optString("notes") + "\n\n" + MEAL_FOOTER,
                        (long) event.getDouble("start"), (long) event.getDouble("end")
                    ).build()
                );
            }
        }
        return apply(changes, events.length());
    }

    private JSObject replaceShopping(PluginCall call) throws Exception {
        JSArray items = call.getArray("items");
        String week = call.getString("week");
        double due = call.getData().optDouble("due");
        if (items == null || week == null || Double.isNaN(due)) throw new IllegalArgumentException("Invalid shopping list");

        ArrayList<ContentProviderOperation> changes = new ArrayList<>();
        deleteEvents(changes, Events.DESCRIPTION + " LIKE ?", "%" + SHOPPING_FOOTER + week);
        if (items.length() > 0) {
            StringBuilder list = new StringBuilder();
            for (int i = 0; i < items.length(); i++) {
                list.append("• ").append(items.getJSONObject(i).getString("title")).append("\n");
            }
            long start = (long) due;
            int event = changes.size();
            changes.add(
                insert(
                    true, ownCalendar(), "Shopping list (" + items.length() + ")", list + "\n" + SHOPPING_FOOTER + week,
                    start, start + 30 * 60 * 1000
                ).withValue(Events.HAS_ALARM, 1).build()
            );
            changes.add(
                ContentProviderOperation.newInsert(asOwner(Reminders.CONTENT_URI))
                    .withValueBackReference(Reminders.EVENT_ID, event)
                    .withValue(Reminders.MINUTES, 0)
                    .withValue(Reminders.METHOD, Reminders.METHOD_ALERT)
                    .build()
            );
        }
        return apply(changes, items.length());
    }

    /** All changes happen together or not at all */
    private JSObject apply(ArrayList<ContentProviderOperation> changes, int count) throws Exception {
        if (!changes.isEmpty()) resolver().applyBatch(CalendarContract.AUTHORITY, changes);
        JSObject result = new JSObject();
        result.put("count", count);
        return result;
    }

    private void deleteEvents(ArrayList<ContentProviderOperation> changes, String selection, String... args) {
        try (
            Cursor cursor = resolver().query(
                Events.CONTENT_URI,
                new String[] { Events._ID, Events.ACCOUNT_NAME, Events.ACCOUNT_TYPE },
                Events.DELETED + " = 0 AND " + selection,
                args,
                null
            )
        ) {
            while (cursor != null && cursor.moveToNext()) {
                boolean own = ACCOUNT.equals(cursor.getString(1)) &&
                    CalendarContract.ACCOUNT_TYPE_LOCAL.equals(cursor.getString(2));
                Uri event = ContentUris.withAppendedId(Events.CONTENT_URI, cursor.getLong(0));
                changes.add(ContentProviderOperation.newDelete(own ? asOwner(event) : event).build());
            }
        }
    }

    private static ContentProviderOperation.Builder insert(
        boolean own, long calendarId, String title, String notes, long start, long end
    ) {
        return ContentProviderOperation.newInsert(own ? asOwner(Events.CONTENT_URI) : Events.CONTENT_URI)
            .withValue(Events.CALENDAR_ID, calendarId)
            .withValue(Events.TITLE, title)
            .withValue(Events.DESCRIPTION, notes)
            .withValue(Events.DTSTART, start)
            .withValue(Events.DTEND, end)
            .withValue(Events.EVENT_TIMEZONE, TimeZone.getDefault().getID());
    }

    private boolean exists(long calendarId) {
        Uri calendar = ContentUris.withAppendedId(Calendars.CONTENT_URI, calendarId);
        try (Cursor cursor = resolver().query(calendar, new String[] { Calendars._ID }, null, null, null)) {
            return cursor != null && cursor.moveToFirst();
        }
    }

    /** The calendar called "ProTeen" on this device, created when it's first needed */
    private long ownCalendar() {
        try (
            Cursor cursor = resolver().query(
                Calendars.CONTENT_URI,
                new String[] { Calendars._ID },
                Calendars.ACCOUNT_NAME + " = ? AND " + Calendars.ACCOUNT_TYPE + " = ?",
                new String[] { ACCOUNT, CalendarContract.ACCOUNT_TYPE_LOCAL },
                null
            )
        ) {
            if (cursor != null && cursor.moveToFirst()) return cursor.getLong(0);
        }

        ContentValues values = new ContentValues();
        values.put(Calendars.ACCOUNT_NAME, ACCOUNT);
        values.put(Calendars.ACCOUNT_TYPE, CalendarContract.ACCOUNT_TYPE_LOCAL);
        values.put(Calendars.NAME, ACCOUNT);
        values.put(Calendars.CALENDAR_DISPLAY_NAME, ACCOUNT);
        values.put(Calendars.CALENDAR_COLOR, 0xFF2F7A4F);
        values.put(Calendars.CALENDAR_ACCESS_LEVEL, Calendars.CAL_ACCESS_OWNER);
        values.put(Calendars.OWNER_ACCOUNT, ACCOUNT);
        values.put(Calendars.VISIBLE, 1);
        values.put(Calendars.SYNC_EVENTS, 1);
        Uri created = resolver().insert(asOwner(Calendars.CONTENT_URI), values);
        if (created == null) throw new IllegalStateException("The ProTeen calendar could not be created");
        return ContentUris.parseId(created);
    }

    private ContentResolver resolver() {
        return getContext().getContentResolver();
    }

    /** Android only lets the owner of a local calendar create it and really delete its events */
    private static Uri asOwner(Uri uri) {
        return uri
            .buildUpon()
            .appendQueryParameter(CalendarContract.CALLER_IS_SYNCADAPTER, "true")
            .appendQueryParameter(Calendars.ACCOUNT_NAME, ACCOUNT)
            .appendQueryParameter(Calendars.ACCOUNT_TYPE, CalendarContract.ACCOUNT_TYPE_LOCAL)
            .build();
    }
}
