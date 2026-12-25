#pragma once
#include "linkage_types.h"
#include "config_types.h"

bool linkage_load(LinkageConfig& cfg);
void linkage_run(LinkageConfig& cfg, AppConfig* appCfg);
void linkage_print(const LinkageConfig& cfg);
void linkage_sync_thresholds_to_slaves(const LinkageConfig& cfg, AppConfig* appCfg);
void linkage_sync_pending_slaves(const LinkageConfig& cfg, AppConfig* appCfg);
void linkage_queue_threshold_update(uint8_t slave_id, const char* node_name, float value);
void linkage_process_pending_updates(LinkageConfig& cfg);

extern volatile bool  g_linkage_reload_flag;
extern LinkageConfig  g_linkageCfg;
