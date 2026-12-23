package com.example.finwise

import android.os.Bundle
import android.util.Log
import io.flutter.embedding.android.FlutterFragmentActivity
import androidx.fragment.app.FragmentActivity

class MainActivity : FlutterFragmentActivity() {
  override fun onCreate(savedInstanceState: Bundle?) {
    super.onCreate(savedInstanceState)
    val isFragment = this is FragmentActivity
    Log.d(
      "MainActivity",
      "Is FragmentActivity: $isFragment, class=${this::class.java.name}"
    )
  }
}
