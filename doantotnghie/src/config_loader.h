#pragma once
#include "config_types.h"

bool config_load(AppConfig& cfg);
void config_build_blocks(AppConfig& cfg);
void config_print(const AppConfig& cfg);
