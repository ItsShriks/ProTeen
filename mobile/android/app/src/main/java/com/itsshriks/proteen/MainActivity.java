package com.itsshriks.proteen;

import android.os.Bundle;
import androidx.activity.EdgeToEdge;
import com.getcapacitor.BridgeActivity;

public class MainActivity extends BridgeActivity {

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        registerPlugin(ProTeenCalendarPlugin.class);
        registerPlugin(ProTeenNotesPlugin.class);
        registerPlugin(ProTeenHealthPlugin.class);
        super.onCreate(savedInstanceState);
        EdgeToEdge.enable(this);
    }
}
