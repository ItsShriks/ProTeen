package com.itsshriks.proteen;

import android.Manifest;
import android.os.Build;
import androidx.core.app.NotificationManagerCompat;
import com.getcapacitor.JSArray;
import com.getcapacitor.JSObject;
import com.getcapacitor.PermissionState;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;
import com.getcapacitor.annotation.Permission;
import com.getcapacitor.annotation.PermissionCallback;

/** Notifications that the phone shows by itself at set times */
@CapacitorPlugin(
    name = "ProTeenNotes",
    permissions = @Permission(alias = "notes", strings = { Manifest.permission.POST_NOTIFICATIONS })
)
public class ProTeenNotesPlugin extends Plugin {

    /** {notes: [{at, title, text}], ask}: replaces everything planned before. Answers {allowed}. */
    @PluginMethod
    public void schedule(PluginCall call) {
        boolean needsAsking = Build.VERSION.SDK_INT >= 33 && getPermissionState("notes") != PermissionState.GRANTED;
        if (needsAsking && call.getBoolean("ask", false)) {
            requestPermissionForAlias("notes", call, "onPermission");
        } else {
            save(call);
        }
    }

    @PermissionCallback
    private void onPermission(PluginCall call) {
        save(call);
    }

    private void save(PluginCall call) {
        boolean allowed = NotificationManagerCompat.from(getContext()).areNotificationsEnabled();
        JSArray notes = call.getArray("notes", new JSArray());
        ProTeenNotesReceiver.save(getContext(), allowed ? notes.toString() : "[]");
        call.resolve(new JSObject().put("allowed", allowed));
    }
}
