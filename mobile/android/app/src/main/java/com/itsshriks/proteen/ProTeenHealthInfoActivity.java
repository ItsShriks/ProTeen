package com.itsshriks.proteen;

import android.app.Activity;
import android.os.Bundle;
import android.widget.TextView;

/** Explains what ProTeen does with Health Connect. Health Connect requires this page. */
public class ProTeenHealthInfoActivity extends Activity {

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        TextView text = new TextView(this);
        int space = Math.round(24 * getResources().getDisplayMetrics().density);
        text.setPadding(space, space, space, space);
        text.setFitsSystemWindows(true);
        text.setTextSize(17);
        text.setText(
            "ProTeen saves the nutrition of meals you mark with \u201cAte it\u201d, and the water you log.\n\n" +
            "It reads water you logged in other apps, so your daily total is right. If you turn it on in " +
            "Settings, it also reads the nutrition of the last 7 days to suggest meals and adjust your goals.\n\n" +
            "ProTeen doesn\u2019t send any of this anywhere."
        );
        setContentView(text);
    }
}
