#pragma once
#include <Arduino.h>

float formula_apply(const char* expr, float raw);
float formula_apply_inverse(const char* expr, float value);
void* formula_compile(const char* expr);
float formula_eval(void* handle, float x);
void  formula_free(void* handle);
