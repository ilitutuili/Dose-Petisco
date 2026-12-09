// Cria a decoração compartilhada dos campos de entrada do app.
import 'package:flutter/material.dart';

InputDecoration appInput(String label, IconData icon) => InputDecoration(
  labelText: label,
  prefixIcon: Icon(icon),
  filled: true,
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide.none,
  ),
);
