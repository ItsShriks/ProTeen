package com.itsshriks.proteen;

import android.app.AlarmManager;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import androidx.core.app.NotificationCompat;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/**
 * Shows the note that is due and sets an alarm for the next one.
 * Also runs after a restart or an update, because Android forgets alarms then.
 */
public class ProTeenNotesReceiver extends BroadcastReceiver {

    private static final String CHANNEL = "meals";
    private static final long TOO_LATE = 60 * 60 * 1000; // the meal is over by then

    @Override
    public void onReceive(Context context, Intent intent) {
        update(context);
    }

    static void save(Context context, String notes) {
        store(context).edit().putString("notes", notes).apply();
        update(context);
    }

    private static SharedPreferences store(Context context) {
        return context.getSharedPreferences("ProTeenNotes", Context.MODE_PRIVATE);
    }

    private static synchronized void update(Context context) {
        long now = System.currentTimeMillis();
        JSONArray later = new JSONArray();
        JSONObject due = null;
        try {
            JSONArray notes = new JSONArray(store(context).getString("notes", "[]"));
            for (int i = 0; i < notes.length(); i++) {
                JSONObject note = notes.getJSONObject(i);
                if (note.getLong("at") > now) later.put(note);
                else if (note.getLong("at") > now - TOO_LATE) due = note;
            }
            store(context).edit().putString("notes", later.toString()).apply();
            if (due != null) show(context, due);

            AlarmManager alarms = context.getSystemService(AlarmManager.class);
            PendingIntent alarm = PendingIntent.getBroadcast(
                context, 0, new Intent(context, ProTeenNotesReceiver.class),
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
            alarms.cancel(alarm);
            if (later.length() > 0) { // sorted by time
                alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, later.getJSONObject(0).getLong("at"), alarm);
            }
        } catch (JSONException e) {
            store(context).edit().remove("notes").apply();
        }
    }

    private static void show(Context context, JSONObject note) throws JSONException {
        NotificationManager manager = context.getSystemService(NotificationManager.class);
        if (!manager.areNotificationsEnabled()) return;
        manager.createNotificationChannel(
            new NotificationChannel(CHANNEL, "Meals", NotificationManager.IMPORTANCE_DEFAULT));
        Intent open = new Intent(context, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        manager.notify(1, new NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_love_note)
            .setColor(0xFF2F7A4F)
            .setContentTitle(note.getString("title"))
            .setContentText(note.getString("text"))
            .setStyle(new NotificationCompat.BigTextStyle().bigText(note.getString("text")))
            .setContentIntent(PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE))
            .setAutoCancel(true)
            .build());
    }
}
