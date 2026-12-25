#pragma once
#include "schedule_types.h"
#include "config_types.h"

bool schedule_load(ScheduleConfig& cfg);
void schedule_run(ScheduleConfig& cfg, AppConfig* appCfg);
void schedule_print(const ScheduleConfig& cfg);

extern volatile bool    g_schedule_reload_flag;
extern ScheduleConfig   g_scheduleCfg;
