#include <Arduino.h>
#include <DHT.h>
#include <WiFi.h>
#include <AsyncTCP.h>
#include <ESPAsyncWebServer.h>
#include <Preferences.h>

// ============================================================================
// CẤU HÌNH WIFI ACCESS POINT (AP MODE) & WEB DASHBOARD TẠI CHỖ
// ============================================================================
#define AP_SSID          "Slave3_KhoHang"
#define AP_PASSWORD      "12345678"

AsyncWebServer server(80);

const char PAGE_INDEX[] PROGMEM = R"rawliteral(
<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Kho Hàng Hóa - Trạm Slave 3</title>
<style>
  :root {
    --bg: #090d16;
    --card: rgba(22, 30, 49, 0.78);
    --card-border: rgba(255, 255, 255, 0.08);
    --text-main: #f8fafc;
    --text-muted: #94a3b8;
    --cyan: #00f0ff;
    --emerald: #10b981;
    --emerald-glow: rgba(16, 185, 129, 0.35);
    --amber: #f59e0b;
    --rose: #ef4444;
    --rose-glow: rgba(239, 68, 68, 0.4);
    --indigo: #6366f1;
  }
  * { box-sizing: border-box; margin: 0; padding: 0; -webkit-tap-highlight-color: transparent; }
  body {
    background-color: var(--bg);
    background-image: 
      radial-gradient(circle at 10% 10%, rgba(0, 240, 255, 0.1) 0%, transparent 40%),
      radial-gradient(circle at 90% 90%, rgba(99, 102, 241, 0.1) 0%, transparent 40%);
    color: var(--text-main);
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif;
    min-height: 100vh;
    padding: 16px 12px 32px 12px;
    display: flex;
    justify-content: center;
  }
  .app-container {
    width: 100%;
    max-width: 500px;
    display: flex;
    flex-direction: column;
    gap: 14px;
  }
  .header-card {
    background: linear-gradient(135deg, rgba(26, 36, 60, 0.85) 0%, rgba(15, 23, 42, 0.95) 100%);
    backdrop-filter: blur(16px);
    -webkit-backdrop-filter: blur(16px);
    border: 1px solid var(--card-border);
    border-radius: 20px;
    padding: 18px 16px;
    box-shadow: 0 10px 30px -5px rgba(0, 0, 0, 0.5), inset 0 1px 0 rgba(255, 255, 255, 0.1);
    position: relative;
    overflow: hidden;
  }
  .header-card::before {
    content: '';
    position: absolute;
    top: 0; left: 0; right: 0; height: 3px;
    background: linear-gradient(90deg, var(--cyan), var(--indigo), var(--emerald));
  }
  .header-top { display: flex; justify-content: space-between; align-items: center; margin-bottom: 8px; }
  .brand-badge {
    display: inline-flex; align-items: center; gap: 6px;
    background: rgba(0, 240, 255, 0.1); border: 1px solid rgba(0, 240, 255, 0.25);
    padding: 4px 10px; border-radius: 20px; font-size: 0.72rem; font-weight: 700;
    color: var(--cyan); text-transform: uppercase;
  }
  .pulse-dot {
    width: 7px; height: 7px; border-radius: 50%;
    background: var(--cyan); box-shadow: 0 0 10px var(--cyan); animation: pulse 1.5s infinite;
  }
  .node-id-pill {
    background: rgba(255, 255, 255, 0.06); border: 1px solid var(--card-border);
    padding: 4px 10px; border-radius: 12px; font-size: 0.75rem; font-weight: 600; color: var(--text-muted);
  }
  .node-id-pill b { color: #fff; }
  .header-title {
    font-size: 1.28rem; font-weight: 800; letter-spacing: -0.3px;
    background: linear-gradient(135deg, #ffffff 0%, #cbd5e1 100%);
    -webkit-background-clip: text; -webkit-text-fill-color: transparent; margin-bottom: 2px;
  }
  .header-subtitle { font-size: 0.8rem; color: var(--text-muted); }
  .hazard-banner {
    display: none;
    background: linear-gradient(135deg, rgba(239, 68, 68, 0.25) 0%, rgba(153, 27, 27, 0.35) 100%);
    border: 1px solid var(--rose); box-shadow: 0 0 25px var(--rose-glow);
    border-radius: 16px; padding: 14px; animation: hazardPulse 1.2s infinite;
  }
  .hazard-banner.active { display: block; }
  .hazard-content { display: flex; gap: 12px; align-items: center; }
  .hazard-icon {
    width: 36px; height: 36px; border-radius: 10px; background: var(--rose);
    display: flex; align-items: center; justify-content: center; flex-shrink: 0;
  }
  .hazard-icon svg { width: 22px; height: 22px; fill: #fff; }
  .hazard-text h4 { font-size: 0.92rem; color: #fecaca; margin-bottom: 2px; }
  .hazard-text p { font-size: 0.75rem; color: #fca5a5; line-height: 1.3; }
  .metrics-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; }
  .metric-card {
    background: var(--card); backdrop-filter: blur(14px); -webkit-backdrop-filter: blur(14px);
    border: 1px solid var(--card-border); border-radius: 18px; padding: 16px 14px;
    box-shadow: 0 8px 24px -4px rgba(0, 0, 0, 0.35); position: relative; overflow: hidden;
  }
  .metric-head { display: flex; justify-content: space-between; align-items: center; margin-bottom: 10px; }
  .metric-icon-wrap { width: 34px; height: 34px; border-radius: 10px; display: flex; align-items: center; justify-content: center; }
  .icon-temp { background: rgba(249, 115, 22, 0.15); }
  .icon-temp svg { width: 18px; height: 18px; fill: #f97316; }
  .icon-hum { background: rgba(14, 165, 233, 0.15); }
  .icon-hum svg { width: 18px; height: 18px; fill: #0ea5e9; }
  .icon-gas { background: rgba(239, 68, 68, 0.15); }
  .icon-gas svg { width: 18px; height: 18px; fill: #ef4444; }
  .metric-tag { font-size: 0.68rem; font-weight: 700; padding: 3px 8px; border-radius: 8px; background: rgba(255, 255, 255, 0.05); color: var(--text-muted); }
  .metric-label { font-size: 0.78rem; font-weight: 600; color: var(--text-muted); text-transform: uppercase; }
  .metric-value-row { display: flex; align-items: baseline; gap: 4px; margin: 6px 0 10px 0; }
  .metric-number { font-size: 2.1rem; font-weight: 800; line-height: 1; letter-spacing: -1px; color: #fff; }
  .metric-unit { font-size: 0.9rem; font-weight: 600; color: var(--text-muted); }
  .bar-container { width: 100%; height: 6px; background: rgba(255, 255, 255, 0.08); border-radius: 4px; overflow: hidden; }
  .bar-fill { height: 100%; border-radius: 4px; transition: width 0.4s ease; }
  .bar-temp { background: linear-gradient(90deg, #38bdf8, #f97316); }
  .bar-hum { background: linear-gradient(90deg, #38bdf8, #2563eb); }
  .bar-gas { background: linear-gradient(90deg, #10b981, #f59e0b, #ef4444); }
  .card-gas-full { grid-column: span 2; background: linear-gradient(135deg, rgba(22, 30, 49, 0.9) 0%, rgba(17, 24, 39, 0.95) 100%); }
  .gas-meta-row { display: flex; justify-content: space-between; align-items: center; margin-top: 8px; font-size: 0.72rem; color: var(--text-muted); }
  .status-pill { padding: 3px 8px; border-radius: 6px; font-size: 0.7rem; font-weight: 700; }
  .pill-safe { background: rgba(16, 185, 129, 0.15); color: #34d399; border: 1px solid rgba(16, 185, 129, 0.3); }
  .pill-danger { background: rgba(239, 68, 68, 0.2); color: #f87171; border: 1px solid var(--rose); animation: pulse 1s infinite; }
  .section-title { font-size: 0.8rem; font-weight: 700; text-transform: uppercase; letter-spacing: 0.8px; color: var(--text-muted); margin: 6px 0 2px 4px; display: flex; align-items: center; gap: 6px; }
  .section-title svg { width: 14px; height: 14px; fill: var(--cyan); }
  .actuator-card {
    background: var(--card); backdrop-filter: blur(14px); -webkit-backdrop-filter: blur(14px);
    border: 1px solid var(--card-border); border-radius: 18px; padding: 16px;
    box-shadow: 0 8px 24px -4px rgba(0, 0, 0, 0.35); display: flex; justify-content: space-between; align-items: center; gap: 12px;
  }
  .actuator-info { display: flex; gap: 12px; align-items: center; }
  .actuator-icon {
    width: 42px; height: 42px; border-radius: 12px; display: flex; align-items: center; justify-content: center;
    background: rgba(255, 255, 255, 0.05); border: 1px solid var(--card-border); flex-shrink: 0;
  }
  .actuator-icon svg { width: 22px; height: 22px; fill: #94a3b8; }
  .actuator-icon.on { background: rgba(16, 185, 129, 0.15); border-color: rgba(16, 185, 129, 0.4); }
  .actuator-icon.on svg { fill: #10b981; }
  .actuator-icon.alarm { background: rgba(239, 68, 68, 0.2); border-color: var(--rose); animation: pulse 0.8s infinite; }
  .actuator-icon.alarm svg { fill: var(--rose); }
  .actuator-text h3 { font-size: 0.95rem; font-weight: 700; color: #fff; margin-bottom: 2px; }
  .actuator-text p { font-size: 0.74rem; color: var(--text-muted); }
  .btn-action {
    border: none; outline: none; padding: 12px 18px; border-radius: 12px; font-size: 0.82rem; font-weight: 700;
    cursor: pointer; transition: all 0.25s ease; display: inline-flex; align-items: center; justify-content: center;
    min-width: 124px; box-shadow: 0 4px 14px rgba(0, 0, 0, 0.25);
  }
  .btn-action:active { transform: scale(0.95); }
  .btn-off { background: #1e293b; border: 1px solid #334155; color: #cbd5e1; }
  .btn-on { background: linear-gradient(135deg, #10b981 0%, #059669 100%); border: 1px solid #34d399; color: #fff; box-shadow: 0 0 20px var(--emerald-glow); }
  .btn-alarm-mute { background: linear-gradient(135deg, #ef4444 0%, #b91c1c 100%); border: 1px solid #f87171; color: #fff; box-shadow: 0 0 20px var(--rose-glow); animation: hazardPulse 1s infinite; }
  .footer-card {
    background: rgba(15, 23, 42, 0.6); border: 1px solid var(--card-border); border-radius: 16px;
    padding: 14px; text-align: center; font-size: 0.73rem; color: var(--text-muted); line-height: 1.6;
  }
  .footer-badges { display: flex; justify-content: center; gap: 8px; margin-bottom: 8px; flex-wrap: wrap; }
  .f-badge { background: rgba(255, 255, 255, 0.05); border: 1px solid var(--card-border); padding: 3px 8px; border-radius: 6px; font-size: 0.68rem; color: #cbd5e1; }
  .f-badge b { color: var(--cyan); }
  @keyframes pulse { 0%, 100% { opacity: 1; } 50% { opacity: 0.4; } }
  @keyframes hazardPulse {
    0%, 100% { box-shadow: 0 0 15px rgba(239, 68, 68, 0.3); border-color: rgba(239, 68, 68, 0.5); }
    50% { box-shadow: 0 0 25px rgba(239, 68, 68, 0.7); border-color: rgba(239, 68, 68, 1); }
  }
</style>
</head>
<body>
<div class="app-container">

  <!-- Header Card -->
  <div class="header-card">
    <div class="header-top">
      <div class="brand-badge">
        <div class="pulse-dot"></div>
        <span>TRỰC TUYẾN • AP MODE</span>
      </div>
      <div class="node-id-pill">SLAVE ID: <b id="sid">3</b></div>
    </div>
    <h1 class="header-title">PHÒNG 3: KHO HÀNG HÓA</h1>
    <div class="header-subtitle">
      <span>Hệ thống giám sát & cảnh báo an toàn LoRa Modbus</span>
    </div>
  </div>

  <!-- Emergency Alert Banner (Auto shows on Gas Hazard) -->
  <div id="hazard-banner" class="hazard-banner">
    <div class="hazard-content">
      <div class="hazard-icon">
        <svg viewBox="0 0 24 24"><path d="M12 2L1 21h22L12 2zm0 3.99L19.53 19H4.47L12 5.99zM11 10v4h2v-4h-2zm0 6v2h2v-2h-2z"/></svg>
      </div>
      <div class="hazard-text">
        <h4>CẢNH BÁO: KHÍ GAS / KHÓI NGUY HIỂM!</h4>
        <p>Phát hiện sự cố khí gas / khói bất thường! Đã tự động ngắt tải Relay 3 và kích hoạt còi báo động.</p>
      </div>
    </div>
  </div>

  <!-- Telemetry Sensor Grid -->
  <div class="section-title">
    <svg viewBox="0 0 24 24"><path d="M19 3H5c-1.1 0-2 .9-2 2v14c0 1.1.9 2 2 2h14c1.1 0 2-.9 2-2V5c0-1.1-.9-2-2-2zm-7 14l-5-5 1.41-1.41L12 14.17l7.59-7.59L21 8l-9 9z"/></svg>
    <span>DỮ LIỆU CẢM BIẾN THỜI GIAN THỰC</span>
  </div>

  <div class="metrics-grid">
    <!-- Temp Card -->
    <div class="metric-card">
      <div class="metric-head">
        <div class="metric-icon-wrap icon-temp">
          <svg viewBox="0 0 24 24"><path d="M15 13V5c0-1.66-1.34-3-3-3S9 3.34 9 5v8c-1.21.91-2 2.37-2 4 0 2.76 2.24 5 5 5s5-2.24 5-5c0-1.63-.79-3.09-2-4zm-4-8c0-.55.45-1 1-1s1 .45 1 1h-1v1h1v2h-1v1h1v1h-2V5z"/></svg>
        </div>
        <span id="temp-tag" class="metric-tag">DHT11</span>
      </div>
      <div class="metric-label">Nhiệt độ kho</div>
      <div class="metric-value-row">
        <span id="temp" class="metric-number">--</span>
        <span class="metric-unit">°C</span>
      </div>
      <div class="bar-container">
        <div id="temp-bar" class="bar-fill bar-temp" style="width: 0%;"></div>
      </div>
    </div>

    <!-- Hum Card -->
    <div class="metric-card">
      <div class="metric-head">
        <div class="metric-icon-wrap icon-hum">
          <svg viewBox="0 0 24 24"><path d="M12 2.69l5.66 5.66a8 8 0 1 1-11.31 0z"/></svg>
        </div>
        <span id="hum-tag" class="metric-tag">Bảo quản</span>
      </div>
      <div class="metric-label">Độ ẩm không khí</div>
      <div class="metric-value-row">
        <span id="hum" class="metric-number">--</span>
        <span class="metric-unit">%</span>
      </div>
      <div class="bar-container">
        <div id="hum-bar" class="bar-fill bar-hum" style="width: 0%;"></div>
      </div>
    </div>

    <!-- MQ-2 Gas Card (Span 2) -->
    <div class="metric-card card-gas-full">
      <div class="metric-head">
        <div class="metric-icon-wrap icon-gas">
          <svg viewBox="0 0 24 24"><path d="M19.48 12.35c-1.57-.56-2.54-1.19-3.55-2.27-2.01-2.13-2.1-5.18-2.1-5.18-1.5 2.1-2.6 4.3-2.6 6.5 0 2.9 2.1 5.3 5 5.8.5.1 1 .1 1.5 0 2.2-.4 3.9-2.2 4.1-4.4.1-.2.1-.3.1-.45-.45.05-1.95.2-2.45-.1zM12 2C6.5 2 2 6.5 2 12c0 2.6 1 5 2.7 6.8L12 22l7.3-3.2c1.7-1.8 2.7-4.2 2.7-6.8 0-5.5-4.5-10-10-10z"/></svg>
        </div>
        <span id="gas-badge" class="status-pill pill-safe">AN TOÀN</span>
      </div>
      <div class="metric-label">Nồng độ Khí Gas / Khói (MQ-2)</div>
      <div class="metric-value-row">
        <span id="gas" class="metric-number">--</span>
        <span class="metric-unit">/ 4095 ADC</span>
      </div>
      <div class="bar-container">
        <div id="gas-bar" class="bar-fill bar-gas" style="width: 0%;"></div>
      </div>
      <div class="gas-meta-row">
        <span>Cảm biến: MQ-2 Gas &amp; Khói</span>
        <span>Ngưỡng báo cháy: <b id="gas-limit-lbl">&gt; 2000 ADC</b></span>
      </div>
    </div>
  </div>

  <!-- Actuators Control Deck -->
  <div class="section-title">
    <svg viewBox="0 0 24 24"><path d="M13 3h-2v10h2V3zm4.83 2.17l-1.42 1.42C17.99 7.86 19 9.81 19 12c0 3.87-3.13 7-7 7s-7-3.13-7-7c0-2.19 1.01-4.14 2.58-5.42L6.17 5.17C4.23 6.82 3 9.26 3 12c0 4.97 4.03 9 9 9s9-4.03 9-9c0-2.74-1.23-5.18-3.17-6.83z"/></svg>
    <span>ĐIỀU KHIỂN THIẾT BỊ TẠI CHỖ</span>
  </div>

  <!-- Relay 3 Card -->
  <div class="actuator-card">
    <div class="actuator-info">
      <div id="relay-icon" class="actuator-icon">
        <svg viewBox="0 0 24 24"><path d="M12 2C6.48 2 2 6.48 2 12s4.48 10 10 10 10-4.48 10-10S17.52 2 12 2zm1 15h-2v-6h2v6zm0-8h-2V7h2v2z"/></svg>
      </div>
      <div class="actuator-text">
        <h3>Relay 3: Hút Ẩm Kho</h3>
        <p id="relay-sub">Tự động khi ẩm &gt; 75.0% hoặc lịch đêm</p>
      </div>
    </div>
    <button id="btn-relay" class="btn-action btn-off" onclick="toggleRelay()">ĐANG TẮT</button>
  </div>

  <!-- Buzzer Card -->
  <div class="actuator-card">
    <div class="actuator-info">
      <div id="buzzer-icon" class="actuator-icon">
        <svg viewBox="0 0 24 24"><path d="M12 22c1.1 0 2-.9 2-2h-4c0 1.1.89 2 2 2zm6-6v-5c0-3.07-1.64-5.64-4.5-6.32V4c0-.83-.67-1.5-1.5-1.5s-1.5.67-1.5 1.5v.68C7.63 5.36 6 7.92 6 11v5l-2 2v1h16v-1l-2-2z"/></svg>
      </div>
      <div class="actuator-text">
        <h3>Còi Báo Động (Buzzer)</h3>
        <p id="buzzer-sub">Tự động kích hoạt khi có sự cố cháy khói</p>
      </div>
    </div>
    <div id="buzzer-badge" class="status-pill pill-safe" style="padding: 8px 16px; font-size: 0.78rem; font-weight: 700;">BÌNH THƯỜNG</div>
  </div>

  <!-- Footer Specs -->
  <div class="footer-card">
    <div class="footer-badges">
      <div class="f-badge">WiFi AP: <b>Slave3_KhoHang</b></div>
      <div class="f-badge">IP: <b>192.168.4.1</b></div>
      <div class="f-badge">LoRa: <b>9600 8N1</b></div>
      <div class="f-badge">Nút cơ: <b>BT3 (IO22)</b></div>
    </div>
    <span>Đồng bộ 2 chiều tức thời với Gateway Master & Nút ấn phần cứng</span><br>
    <span style="font-size:0.68rem; color:#64748b;">Trạng thái cập nhật: <b id="ping-status" style="color:var(--cyan);">Vừa xong</b></span>
  </div>

</div>

<script>
let relayState = false;
let isUpdating = false;

function updateUI(d) {
  document.getElementById('temp').innerText = d.temp.toFixed(1);
  document.getElementById('hum').innerText = d.hum.toFixed(1);
  document.getElementById('gas').innerText = d.gas;
  document.getElementById('sid').innerText = d.slave_id;

  let tPct = Math.min(Math.max((d.temp / 50.0) * 100, 0), 100);
  document.getElementById('temp-bar').style.width = tPct + '%';

  let hPct = Math.min(Math.max(d.hum, 0), 100);
  document.getElementById('hum-bar').style.width = hPct + '%';

  let gPct = Math.min(Math.max((d.gas / 4095.0) * 100, 0), 100);
  document.getElementById('gas-bar').style.width = gPct + '%';

  const hLim = (d.hum_lim != null) ? Number(d.hum_lim) : 75.0;
  const gLim = (d.gas_lim != null) ? Number(d.gas_lim) : 2000;
  const tLim = (d.temp_lim != null) ? Number(d.temp_lim) : 40.0;
  const glEl = document.getElementById('gas-limit-lbl');
  if (glEl) glEl.innerText = '> ' + Math.round(gLim) + ' ADC';

  const tt = document.getElementById('temp-tag');
  if (d.temp > tLim) {
    tt.innerText = 'NHIỆT CAO (>' + tLim.toFixed(1) + '°C)';
    tt.style.color = '#ef4444';
  } else {
    tt.innerText = 'DHT11 (Ngưỡng ' + tLim.toFixed(1) + '°C)';
    tt.style.color = '#94a3b8';
  }

  const ht = document.getElementById('hum-tag');
  if (d.hum > hLim) {
    ht.innerText = 'ẨM CAO (>' + hLim.toFixed(1) + '%)';
    ht.style.color = '#38bdf8';
  } else {
    ht.innerText = 'BẢO QUẢN (<=' + hLim.toFixed(1) + '%)';
    ht.style.color = '#94a3b8';
  }

  const gb = document.getElementById('gas-badge');
  const hb = document.getElementById('hazard-banner');
  if (d.alarm) {
    gb.className = 'status-pill pill-danger';
    gb.innerText = 'CẢNH BÁO!';
    hb.className = 'hazard-banner active';
  } else {
    gb.className = 'status-pill pill-safe';
    gb.innerText = 'AN TOÀN';
    hb.className = 'hazard-banner';
  }

  relayState = d.relay;
  const br = document.getElementById('btn-relay');
  const ri = document.getElementById('relay-icon');
  const rs = document.getElementById('relay-sub');
  if (relayState) {
    br.className = 'btn-action btn-on';
    br.innerHTML = '⚡ ĐANG BẬT';
    ri.className = 'actuator-icon on';
    rs.innerText = 'Đang chạy hút ẩm / thông gió';
    rs.style.color = '#34d399';
  } else {
    br.className = 'btn-action btn-off';
    br.innerHTML = 'ĐANG TẮT';
    ri.className = 'actuator-icon';
    rs.innerText = 'Tự động khi ẩm > ' + hLim.toFixed(1) + '% hoặc lịch đêm';
    rs.style.color = '#94a3b8';
  }

  const bBadge = document.getElementById('buzzer-badge');
  const bi = document.getElementById('buzzer-icon');
  const bs = document.getElementById('buzzer-sub');
  if (d.alarm) {
    bBadge.className = 'status-pill pill-danger';
    bBadge.innerText = '🚨 ĐANG HÚ CÒI!';
    bi.className = 'actuator-icon alarm';
    bs.innerText = 'Đang phát cảnh báo sự cố khẩn cấp!';
    bs.style.color = '#f87171';
  } else {
    bBadge.className = 'status-pill pill-safe';
    bBadge.innerText = 'BÌNH THƯỜNG';
    bi.className = 'actuator-icon';
    bs.innerText = 'Tự động kích hoạt khi có sự cố cháy khói';
    bs.style.color = '#94a3b8';
  }

  document.getElementById('ping-status').innerText = new Date().toLocaleTimeString('vi-VN');
}

function fetchStatus() {
  if (isUpdating) return;
  fetch('/api/status')
    .then(r => r.json())
    .then(d => updateUI(d))
    .catch(e => console.log(e));
}

function toggleRelay() {
  isUpdating = true;
  fetch('/api/relay', { method: 'POST' })
    .then(r => r.json())
    .then(d => {
      isUpdating = false;
      fetchStatus();
    })
    .catch(e => { isUpdating = false; });
}

function muteBuzzer() {
  isUpdating = true;
  fetch('/api/buzzer', { method: 'POST' })
    .then(r => r.json())
    .then(d => {
      isUpdating = false;
      fetchStatus();
    })
    .catch(e => { isUpdating = false; });
}

setInterval(fetchStatus, 1200);
fetchStatus();
</script>
</body>
</html>
)rawliteral";

// ============================================================================
// CẤU HÌNH PHẦN CỨNG THEO SƠ ĐỒ NGUYÊN LÝ ESP32 WROOM-32
// ============================================================================

// --- 1. CỤM DIP SWITCH 4-BIT (Chọn Slave ID) ---
#define PIN_DIP_SW1       35   // Slave 1 (IO35) - Cần trở kéo ngoài 10k lên 3.3V nếu dùng
#define PIN_DIP_SW2       32   // Slave 2 (IO32)
#define PIN_DIP_SW3       33   // Slave 3 (IO33) -> PHÒNG 3: GẠT ON (NỐI GND)
#define PIN_DIP_SW4       25   // Slave 4 (IO25) -> Self-Test Mode

// --- 2. CẢM BIẾN ---
#define PIN_DHT           27   // DHT11 Data (IO27)
#define DHT_TYPE          DHT11
#define PIN_MQ2_GAS       36   // Cảm biến Gas/Khói MQ-2 (SENSOR_VP / GPIO36 - ADC1)
#define PIN_ACS712        34   // Cảm biến dòng ACS712 (IO34 - Phòng 3 không dùng)

// --- 3. ĐIỀU KHIỂN CÔNG SUẤT & CÒI ---
// Phòng 3 sử dụng relay3
#define PIN_RELAY3        23   // Relay 3 (IO23) - Tải chính Phòng 3 (Máy hút ẩm / Quạt kho)
#define PIN_BUZZER        13   // Còi Buzzer (IO13)
#define PIN_LED_STATUS    2    // LED onboard (IO2)

// Mức kích hoạt Relay: Mạch của bạn dùng mức HIGH = BẬT, LOW = TẮT
#define RELAY_ACTIVE_LEVEL   HIGH  // HIGH = Đóng tiếp điểm (BẬT)
#define RELAY_INACTIVE_LEVEL LOW   // LOW  = Ngắt tiếp điểm (TẮT)

// --- 4. NÚT BẤM CƠ TẠI CHỖ ---
// Phòng 3 sử dụng nút BT3
#define PIN_BT3           22   // Nút bấm BT3 (IO22) - Bật/Tắt Relay3 & Mute còi

// --- 5. GIAO TIẾP LORA UART2 ---
#define LORA_RX_PIN       16   // RX2 ESP32 (IO16) nối TXD LoRa
#define LORA_TX_PIN       17   // TX2 ESP32 (IO17) nối RXD LoRa
#define LORA_BAUDRATE     9600 // Khớp với cấu hình Gateway

// ============================================================================
// ĐỐI TƯỢNG CẢM BIẾN & BIẾN TRẠNG THÁI TOÀN CỤC
// ============================================================================
DHT dht(PIN_DHT, DHT_TYPE);

uint8_t  g_slave_id       = 0;        // Mặc định 0 (chờ đọc công tắc DIP)
bool     g_relay_state    = false;    // Trạng thái Relay 3: false = OFF, true = ON
bool     g_alarm_active   = false;    // Báo động khẩn cấp (khói hoặc nhiệt quá cao)
bool     g_alarm_muted    = false;    // Đã ấn nút tắt còi

// Dữ liệu đo đạc thực tế
float    g_temperature    = 25.0f;    // °C
float    g_humidity       = 60.0f;    // %
int      g_gas_raw        = 0;        // ADC raw 0..4095

// Cấu hình NVS & Ngưỡng cài đặt động (đồng bộ từ Gateway qua Modbus FC16)
Preferences slavePrefs;
float    g_hum_trip_threshold  = 75.0f;   // Ngưỡng độ ẩm bật quạt/hút ẩm kho (%)
int      g_gas_trip_threshold  = 2000;    // Ngưỡng phát hiện khói/gas kho (raw ADC)
float    g_temp_trip_threshold = 40.0f;   // Ngưỡng quá nhiệt kho hàng (°C)

// Thời gian chu kỳ
uint32_t last_sensor_read = 0;
uint32_t last_buzzer_beep = 0;
uint32_t buzzer_off_time  = 0;

// ============================================================================
// DỮ LIỆU MODBUS RTU SLAVE (Khớp với Gateway slave_3.json)
// Coil 0        -> Relay 3 (Coil_2) (FC1 Read, FC5 Write)
// Coil 1        -> Còi Buzzer (Buzzer_2) (FC1 Read, FC5 Write) - Cảnh báo từ Gateway
// Reg 0,1       -> Temperature2 (Float ABCD, raw = temp * 10, để Master nhân 0.1)
// Reg 2,3       -> Humidity2 (Float ABCD, raw = hum * 10, để Master nhân 0.1)
// Reg 4,5       -> Gas_2 (Float ABCD, raw = gas_raw)
// Reg 6,7       -> Hum_Limit (Float ABCD, raw = threshold * 10, rw = 1)
// Reg 8,9       -> Gas_Limit (Float ABCD, raw = threshold, rw = 1)
// Reg 10,11     -> Temp_Limit (Float ABCD, raw = threshold * 10, rw = 1)
// ============================================================================
static uint8_t  coil_data[2]   = {0, 0};      // Coil 0: Relay 3, Coil 1: Buzzer
static uint16_t hold_regs[16]  = {0};         // Holding registers 0..15

// Helper: Float IEEE-754 <-> FLOAT ABCD (2 thanh ghi 16-bit)
static void float_to_abcd(float val, uint16_t *regs) {
    union { float f; uint16_t w[2]; } u;
    u.f     = val;
    regs[0] = u.w[1];  // High word
    regs[1] = u.w[0];  // Low word
}

static float abcd_to_float(const uint16_t *regs) {
    union { float f; uint16_t w[2]; } u;
    u.w[1] = regs[0];
    u.w[0] = regs[1];
    return u.f;
}

// Hàm tính CRC16 chuẩn Modbus RTU
static uint16_t crc16_modbus(const uint8_t* buf, uint16_t len) {
    uint16_t crc = 0xFFFF;
    for (uint16_t i = 0; i < len; i++) {
        crc ^= buf[i];
        for (uint8_t j = 0; j < 8; j++) {
            if (crc & 0x0001) { crc >>= 1; crc ^= 0xA001; }
            else                 crc >>= 1;
        }
    }
    return crc;
}

// In HEX để debug qua Serial Monitor
void print_hex(const uint8_t* buf, uint16_t len) {
    for (uint16_t i = 0; i < len; i++) {
        Serial.printf("%02X ", buf[i]);
    }
    Serial.println();
}

// ============================================================================
// ĐIỀU KHIỂN CÒI BUZZER
// ============================================================================
void buzzer_beep(uint16_t duration_ms) {
    // Để trống: Không kêu bíp khi thao tác thường, chỉ còi hú khi có sự cố khói gas
}

void buzzer_loop() {
    // Còi CHỈ hoạt động khi có báo động khói/gas và chưa bấm nút mute
    if (g_alarm_active && !g_alarm_muted) {
        if (millis() - last_buzzer_beep > 600) {
            last_buzzer_beep = millis();
            digitalWrite(PIN_BUZZER, !digitalRead(PIN_BUZZER));
        }
    } else {
        digitalWrite(PIN_BUZZER, LOW);
    }
}

// ============================================================================
// CẬP NHẬT TRẠNG THÁI RELAY
// ============================================================================
void set_relay(bool state) {
    g_relay_state = state;
    digitalWrite(PIN_RELAY3, state ? RELAY_ACTIVE_LEVEL : RELAY_INACTIVE_LEVEL);
    digitalWrite(PIN_LED_STATUS, state ? HIGH : LOW);
    coil_data[0] = state ? 1 : 0;
}

void set_buzzer(bool state) {
    g_alarm_active = state;
    coil_data[1]   = state ? 1 : 0;
    if (state) {
        g_alarm_muted = false;
        digitalWrite(PIN_BUZZER, HIGH);
    } else {
        digitalWrite(PIN_BUZZER, LOW);
        buzzer_off_time = 0;
    }
}

// ============================================================================
// ĐỌC VÀ XÁC ĐỊNH SLAVE ID TỪ DIP SWITCH (Chỉ dùng INPUT thuần)
// NẾU KHÔNG GẠT CÔNG TẮC NÀO -> ID = 0 (KHÔNG TRUYỀN, KHÔNG PHẢN HỒI MODBUS)
// ============================================================================
uint8_t detect_dip_switch() {
    int sw1 = digitalRead(PIN_DIP_SW1);
    int sw2 = digitalRead(PIN_DIP_SW2);
    int sw3 = digitalRead(PIN_DIP_SW3);
    int sw4 = digitalRead(PIN_DIP_SW4);

    // 1. Nếu tất cả công tắc đều TẮT -> ID = 0 (Khóa truyền thông)
    // Mạch kéo trở lên (Active LOW): cả 4 chân đều HIGH (1,1,1,1)
    if (sw1 == HIGH && sw2 == HIGH && sw3 == HIGH && sw4 == HIGH) return 0;
    // Mạch kéo trở xuống (Active HIGH): cả 4 chân đều LOW (0,0,0,0)
    if (sw1 == LOW && sw2 == LOW && sw3 == LOW && sw4 == LOW) return 0;

    // 2. Mạch Active LOW (Gạt ON nối GND = mức LOW):
    if (sw3 == LOW && sw2 == HIGH) return 3; // Ưu tiên Slave 3 (Phòng 3)
    if (sw1 == LOW) return 1;
    if (sw2 == LOW) return 2;
    if (sw4 == LOW) return 4;

    // 3. Mạch Active HIGH (Gạt ON nối 3.3V = mức HIGH):
    if (sw3 == HIGH && sw2 == LOW) return 3; // Ưu tiên Slave 3 (Phòng 3)
    if (sw1 == HIGH) return 1;
    if (sw2 == HIGH) return 2;
    if (sw4 == HIGH) return 4;

    return 0;
}

void update_dip_switch_status() {
    uint8_t detected = detect_dip_switch();
    static uint8_t last_detected = 255;
    
    if (detected != last_detected) {
        last_detected = detected;
        g_slave_id = detected;
        
        int s1 = digitalRead(PIN_DIP_SW1);
        int s2 = digitalRead(PIN_DIP_SW2);
        int s3 = digitalRead(PIN_DIP_SW3);
        int s4 = digitalRead(PIN_DIP_SW4);
        Serial.printf("\n[DIP ĐỔI TRẠNG THÁI TỨC THÌ] Pins: SW1(IO35)=%d | SW2(IO32)=%d | SW3(IO33)=%d | SW4(IO25)=%d\n",
                      s1, s2, s3, s4);

        if (g_slave_id == 0) {
            Serial.println("  --> [ID=0] Tất cả công tắc đều TẮT: KHÓA TRUYỀN NHẬN MODBUS/LORA!");
        } else if (g_slave_id == 3) {
            Serial.println("  --> [ID=3] ĐÃ GẠT CÔNG TẮC 3 -> PHÒNG 3! BẮT ĐẦU TRUYỀN NHẬN NGAY.");
        } else if (g_slave_id == 1) {
            Serial.println("  --> [ID=1] ĐÃ GẠT CÔNG TẮC 1 -> PHÒNG 1!");
        } else if (g_slave_id == 2) {
            Serial.println("  --> [ID=2] ĐÃ GẠT CÔNG TẮC 2 -> PHÒNG 2!");
        } else if (g_slave_id == 4) {
            Serial.println("  --> [ID=4] ĐÃ GẠT CÔNG TẮC 4 -> CHẾ ĐỘ TEST!");
        }
    }
}

// ============================================================================
// XỬ LÝ NÚT NHẤN TẠI CHỖ BT3 (GPIO 22)
// ============================================================================
void handle_button() {
    static int last_btn_reading = HIGH;
    static uint32_t last_debounce_time = 0;
    static bool button_pressed = false;

    int reading = digitalRead(PIN_BT3);

    if (reading != last_btn_reading) {
        last_debounce_time = millis();
    }

    if ((millis() - last_debounce_time) > 40) { // Debounce 40ms
        if (reading == LOW && !button_pressed) {
            button_pressed = true;

            // Nếu đang có báo động hú còi -> Nhấn nút để tắt còi (Alarm Mute)
            if (g_alarm_active && !g_alarm_muted) {
                g_alarm_muted = true;
                coil_data[1] = 0;
                digitalWrite(PIN_BUZZER, LOW);
                Serial.println("[BTN] BT3 PRESSED -> ĐÃ TẮT CÒI BÁO ĐỘNG (ALARM MUTED)!");
            } else {
                // Đảo trạng thái Relay 3 tại chỗ
                bool new_state = !g_relay_state;
                set_relay(new_state);
                Serial.printf("[BTN] BT3 PRESSED -> Relay 3 = %s (Coil_2 = %d)\n", 
                              new_state ? "ON" : "OFF", coil_data[0]);
            }
        } else if (reading == HIGH) {
            button_pressed = false;
        }
    }

    last_btn_reading = reading;
}

// ============================================================================
// ĐỌC CẢM BIẾN ĐỊNH KỲ (DHT11, MQ-2)
// ============================================================================
void read_sensors() {
    if (millis() - last_sensor_read < 2000) return; // Đọc mỗi 2 giây
    last_sensor_read = millis();

    // 1. Đọc DHT11
    float t = dht.readTemperature();
    float h = dht.readHumidity();

    if (!isnan(t) && !isnan(h)) {
        g_temperature = t;
        g_humidity    = h;
    } else {
        Serial.println("[DHT] Cảnh báo: Không đọc được DHT11 (kiểm tra chân IO27 và trở kéo)!");
    }

    // 2. Đọc cảm biến khói Gas MQ-2
    g_gas_raw = analogRead(PIN_MQ2_GAS);

    // 3. Logic tự động bảo vệ tại biên:
    // Cảnh báo khói/cháy nếu nồng độ Gas vượt ngưỡng (> g_gas_trip_threshold raw ADC)
    if (g_gas_raw > g_gas_trip_threshold) {
        if (!g_alarm_active) {
            g_alarm_active = true;
            g_alarm_muted  = false;
            coil_data[1]   = 1;
            Serial.printf("[ALARM] PHÁT HIỆN KHÓI/GAS NGUY HIỂM! ADC = %d (> %d)\n", g_gas_raw, g_gas_trip_threshold);
        }
    } else {
        if (g_alarm_active && g_gas_raw <= (g_gas_trip_threshold - 200)) {
            g_alarm_active = false;
            g_alarm_muted  = false;
            coil_data[1]   = 0;
            digitalWrite(PIN_BUZZER, LOW);
            Serial.printf("[ALARM] Khói/Gas trở lại an toàn (<= %d). Đã tắt còi báo động.\n", g_gas_trip_threshold - 200);
        }
    }

    // 4. Đóng gói dữ liệu vào Holding Registers cho Gateway:
    // Khớp 100% với slave_3.json:
    // Reg 0, 1   -> Temperature2 (x*0.1)
    // Reg 2, 3   -> Humidity2    (x*0.1)
    // Reg 4, 5   -> Gas_2        (raw ADC)
    // Reg 6, 7   -> Hum_Limit    (x*0.1, rw=1)
    // Reg 8, 9   -> Gas_Limit    (raw ADC, rw=1)
    // Reg 10, 11 -> Temp_Limit   (x*0.1, rw=1)
    float raw_temp_for_gateway = g_temperature * 10.0f;
    float raw_hum_for_gateway  = g_humidity * 10.0f;

    float_to_abcd(raw_temp_for_gateway,          &hold_regs[0]);  // Reg 0, 1: Temperature2
    float_to_abcd(raw_hum_for_gateway,           &hold_regs[2]);  // Reg 2, 3: Humidity2
    float_to_abcd((float)g_gas_raw,              &hold_regs[4]);  // Reg 4, 5: Gas_2
    float_to_abcd(g_hum_trip_threshold * 10.0f,  &hold_regs[6]);  // Reg 6, 7: Hum_Limit
    float_to_abcd((float)g_gas_trip_threshold,   &hold_regs[8]);  // Reg 8, 9: Gas_Limit
    float_to_abcd(g_temp_trip_threshold * 10.0f, &hold_regs[10]); // Reg 10, 11: Temp_Limit

    Serial.printf("[SENSOR P3 | %s] Temp: %.1f°C | Hum: %.1f%% | Gas ADC: %d | Relay3: %s\n",
                  (g_slave_id == 3) ? "ID=3 (ĐANG TRUYỀN LORA)" : "ID=0 (KHÓA TRUYỀN LORA)",
                  g_temperature, g_humidity, g_gas_raw, g_relay_state ? "ON" : "OFF");
}

// ============================================================================
// XỬ LÝ GIAO THỨC MODBUS RTU OVER LORA
// ============================================================================
void handle_modbus_rtu() {
    if (!Serial2.available()) return;

    delay(40); // Đợi nhận trọn vẹn khung truyền Modbus qua LoRa
    uint8_t req[64];
    uint16_t len = 0;

    while (Serial2.available() && len < sizeof(req)) {
        req[len++] = Serial2.read();
    }

    if (len < 4) return; // Khung truyền quá ngắn

    Serial.print("[RX <-- GATEWAY] ");
    print_hex(req, len);

    // Kiểm tra CRC16
    uint16_t crc_calc = crc16_modbus(req, len - 2);
    uint16_t crc_recv = (uint16_t)req[len - 2] | ((uint16_t)req[len - 1] << 8);
    if (crc_calc != crc_recv) {
        Serial.printf("[ERROR] Sai mã CRC16! Tính: %04X, Nhận: %04X\n", crc_calc, crc_recv);
        return;
    }

    uint8_t target_slave_id = req[0];
    uint8_t fc              = req[1];

    // Khóa truyền nhận tuyệt đối nếu chưa gạt công tắc (g_slave_id == 0)
    if (g_slave_id == 0) {
        Serial.printf("[LORA TỪ CHỐI] Nhận yêu cầu từ Gateway cho ID=%d nhưng công tắc chưa bật (ID=0) -> KHÔNG PHẢN HỒI!\n", target_slave_id);
        return;
    }

    // Không phải ID của mình -> Bỏ qua
    if (target_slave_id != g_slave_id) {
        return;
    }

    uint8_t resp[64];
    uint16_t resp_len = 0;

    // --- FC = 01: ĐỌC TRẠNG THÁI COIL (Relay 3 & Còi Buzzer) ---
    if (fc == 1) {
        uint16_t addr  = (req[2] << 8) | req[3];
        uint16_t count = (req[4] << 8) | req[5];

        if (addr + count <= 2) {
            resp[0] = target_slave_id;
            resp[1] = fc;
            resp[2] = 1; // 1 byte dữ liệu chứa các bit coil
            uint8_t byte_val = 0;
            for (uint16_t i = 0; i < count; i++) {
                if (coil_data[addr + i]) {
                    byte_val |= (1 << i);
                }
            }
            resp[3] = byte_val;
            resp_len = 4;
        }
    }
    // --- FC = 03: ĐỌC HOLDING REGISTERS (Cảm biến & Ngưỡng cài đặt) ---
    else if (fc == 3) {
        uint16_t addr  = (req[2] << 8) | req[3];
        uint16_t count = (req[4] << 8) | req[5];

        if (addr + count <= 16) {
            resp[0] = target_slave_id;
            resp[1] = fc;
            resp[2] = (uint8_t)(count * 2); // Số byte dữ liệu

            for (uint16_t i = 0; i < count; i++) {
                resp[3 + i * 2]     = (hold_regs[addr + i] >> 8) & 0xFF;
                resp[3 + i * 2 + 1] = hold_regs[addr + i] & 0xFF;
            }
            resp_len = 3 + count * 2;
        }
    }
    // --- FC = 05: GHI COIL ĐƠN (Gateway điều khiển Bật/Tắt Relay hoặc Còi từ xa) ---
    else if (fc == 5) {
        uint16_t addr  = (req[2] << 8) | req[3];
        uint16_t value = (req[4] << 8) | req[5];
        bool turn_on = (value == 0xFF00);

        if (addr == 0) {
            set_relay(turn_on);
            Serial.printf("[MB FC5] Gateway lệnh Relay 3 -> %s\n", turn_on ? "ON" : "OFF");

            // Echo chuẩn Modbus FC5
            memcpy(resp, req, len - 2);
            resp_len = len - 2;
        } else if (addr == 1) {
            set_buzzer(turn_on);
            Serial.printf("[MB FC5] Gateway lệnh Còi Buzzer -> %s\n", turn_on ? "ON (HÚ CÒI BÁO ĐỘNG)" : "OFF (TẮT CÒI)");

            // Echo chuẩn Modbus FC5
            memcpy(resp, req, len - 2);
            resp_len = len - 2;
        }
    }
    // --- FC = 16 (0x10): GHI NHIỀU HOLDING REGISTERS (Đồng bộ Float ABCD từ Gateway) ---
    else if (fc == 16) {
        uint16_t addr  = (req[2] << 8) | req[3];
        uint16_t count = (req[4] << 8) | req[5];
        uint8_t  bytes = req[6];

        if (addr + count <= 16 && bytes == count * 2) {
            for (uint16_t i = 0; i < count; i++) {
                hold_regs[addr + i] = ((uint16_t)req[7 + i * 2] << 8) | req[7 + i * 2 + 1];
            }

            // Ghi Hum_Limit tại thanh ghi 6 (Float ABCD, 2 thanh ghi 6 & 7)
            if (addr == 6 && count >= 2) {
                float raw_hum = abcd_to_float(&hold_regs[6]);
                float new_hum = raw_hum * 0.1f; // in_form Gateway nhân 10
                if (new_hum >= 20.0f && new_hum <= 99.0f) {
                    g_hum_trip_threshold = new_hum;
                    slavePrefs.begin("slave_cfg", false);
                    slavePrefs.putFloat("hum_lim", g_hum_trip_threshold);
                    slavePrefs.end();
                    Serial.printf("[MB FC16] Gateway đã đồng bộ Hum_Limit mới: %.1f%% (Đã lưu Flash NVS!)\n", g_hum_trip_threshold);
                }
            }
            // Ghi Gas_Limit tại thanh ghi 8 (Float ABCD, 2 thanh ghi 8 & 9)
            else if (addr == 8 && count >= 2) {
                float raw_gas = abcd_to_float(&hold_regs[8]);
                int new_gas = (int)raw_gas;
                if (new_gas >= 100 && new_gas <= 4095) {
                    g_gas_trip_threshold = new_gas;
                    slavePrefs.begin("slave_cfg", false);
                    slavePrefs.putInt("gas_lim", g_gas_trip_threshold);
                    slavePrefs.end();
                    Serial.printf("[MB FC16] Gateway đã đồng bộ Gas_Limit mới: %d (Đã lưu Flash NVS!)\n", g_gas_trip_threshold);
                }
            }
            // Ghi Temp_Limit tại thanh ghi 10 (Float ABCD, 2 thanh ghi 10 & 11)
            else if (addr == 10 && count >= 2) {
                float raw_temp = abcd_to_float(&hold_regs[10]);
                float new_temp = raw_temp * 0.1f; // in_form Gateway nhân 10
                if (new_temp >= 10.0f && new_temp <= 80.0f) {
                    g_temp_trip_threshold = new_temp;
                    slavePrefs.begin("slave_cfg", false);
                    slavePrefs.putFloat("temp_lim", g_temp_trip_threshold);
                    slavePrefs.end();
                    Serial.printf("[MB FC16] Gateway đã đồng bộ Temp_Limit mới: %.1f°C (Đã lưu Flash NVS!)\n", g_temp_trip_threshold);
                }
            }

            // Phản hồi chuẩn Modbus FC16 (echo 6 bytes đầu: slave, fc, addr_h, addr_l, count_h, count_l)
            memcpy(resp, req, 6);
            resp_len = 6;
        }
    }

    // Gửi phản hồi về Gateway kèm CRC16
    if (resp_len > 0) {
        uint16_t crc = crc16_modbus(resp, resp_len);
        resp[resp_len++] = crc & 0xFF;
        resp[resp_len++] = (crc >> 8) & 0xFF;

        Serial2.write(resp, resp_len);
        Serial.print("[TX --> GATEWAY] ");
        print_hex(resp, resp_len);
    }
}

// ============================================================================
// KHỞI TẠO CÁC ENDPOINT CHO WEB DASHBOARD TẠI CHỖ (ASYNC WEBSERVER)
// ============================================================================
void init_web_server() {
    server.on("/", HTTP_GET, [](AsyncWebServerRequest *request) {
        request->send_P(200, "text/html", PAGE_INDEX);
    });

    server.on("/api/status", HTTP_GET, [](AsyncWebServerRequest *request) {
        char json[240];
        snprintf(json, sizeof(json),
                 "{\"temp\":%.1f,\"hum\":%.1f,\"gas\":%d,\"relay\":%s,\"alarm\":%s,\"slave_id\":%d,\"hum_lim\":%.1f,\"gas_lim\":%d,\"temp_lim\":%.1f}",
                 g_temperature, g_humidity, g_gas_raw,
                 g_relay_state ? "true" : "false",
                 g_alarm_active ? "true" : "false",
                 g_slave_id,
                 g_hum_trip_threshold, g_gas_trip_threshold, g_temp_trip_threshold);
        request->send(200, "application/json", json);
    });

    server.on("/api/relay", HTTP_POST, [](AsyncWebServerRequest *request) {
        bool new_state = !g_relay_state;
        set_relay(new_state);
        Serial.printf("[WEB AP] Online Click -> Relay 3 = %s\n", new_state ? "ON" : "OFF");
        char json[40];
        snprintf(json, sizeof(json), "{\"relay\":%s}", new_state ? "true" : "false");
        request->send(200, "application/json", json);
    });

    server.on("/api/buzzer", HTTP_POST, [](AsyncWebServerRequest *request) {
        set_buzzer(false);
        g_alarm_muted = true;
        Serial.println("[WEB AP] Online Click -> Tắt còi báo động (Alarm Mute)");
        request->send(200, "application/json", "{\"alarm\":false}");
    });
}

// ============================================================================
// SETUP
// ============================================================================
void setup() {
    Serial.begin(115200);
    delay(50);
    Serial.println("\n==============================================");
    Serial.println("  ESP32 SLAVE 3 - PHÒNG 3: KHO HÀNG HÓA");
    Serial.println("  Modbus RTU LoRa (9600 8N1) + Local WiFi AP Web");
    Serial.println("==============================================");

    // Cấu hình chân Output (đảm bảo mức LOW ngắt Relay ngay từ đầu)
    digitalWrite(PIN_RELAY3, RELAY_INACTIVE_LEVEL);
    pinMode(PIN_RELAY3, OUTPUT);
    digitalWrite(PIN_BUZZER, LOW);
    pinMode(PIN_BUZZER, OUTPUT);
    digitalWrite(PIN_LED_STATUS, LOW);
    pinMode(PIN_LED_STATUS, OUTPUT);

    set_relay(false);  // Khởi động Relay ở trạng thái TẮT
    set_buzzer(false); // Khởi động Còi ở trạng thái TẮT

    // Cấu hình nút nhấn BT3
    pinMode(PIN_BT3, INPUT_PULLUP);

    // Khởi tạo cảm biến
    dht.begin();
    pinMode(PIN_MQ2_GAS, INPUT);

    // Cấu hình chân công tắc DIP dạng INPUT thuần
    pinMode(PIN_DIP_SW1, INPUT);
    pinMode(PIN_DIP_SW2, INPUT);
    pinMode(PIN_DIP_SW3, INPUT);
    pinMode(PIN_DIP_SW4, INPUT);
    delay(20); // Ổn định điện áp các chân sau reset

    // Đọc trạng thái DIP Switch ban đầu tức thì khi reset
    update_dip_switch_status();

    // Khôi phục ngưỡng cài đặt từ Flash NVS (Preferences)
    slavePrefs.begin("slave_cfg", false);
    g_hum_trip_threshold  = slavePrefs.getFloat("hum_lim", 75.0f);
    g_gas_trip_threshold  = slavePrefs.getInt("gas_lim", 2000);
    g_temp_trip_threshold = slavePrefs.getFloat("temp_lim", 40.0f);
    slavePrefs.end();
    Serial.printf("[NVS] Khôi phục ngưỡng: Hum_Limit = %.1f%% | Gas_Limit = %d | Temp_Limit = %.1f°C\n",
                  g_hum_trip_threshold, g_gas_trip_threshold, g_temp_trip_threshold);

    // Khởi tạo thanh ghi Modbus ban đầu (Khớp slave_3.json)
    float raw_temp = g_temperature * 10.0f;
    float raw_hum  = g_humidity * 10.0f;
    float_to_abcd(raw_temp, &hold_regs[0]); // Reg 0, 1: Temperature2
    float_to_abcd(raw_hum,  &hold_regs[2]); // Reg 2, 3: Humidity2
    float_to_abcd(0.0f,     &hold_regs[4]); // Reg 4, 5: Gas_2
    float_to_abcd(g_hum_trip_threshold * 10.0f,  &hold_regs[6]);  // Reg 6, 7: Hum_Limit
    float_to_abcd((float)g_gas_trip_threshold,   &hold_regs[8]);  // Reg 8, 9: Gas_Limit
    float_to_abcd(g_temp_trip_threshold * 10.0f, &hold_regs[10]); // Reg 10, 11: Temp_Limit

    // Khởi tạo UART2 kết nối Module LoRa
    Serial2.begin(LORA_BAUDRATE, SERIAL_8N1, LORA_RX_PIN, LORA_TX_PIN);
    Serial.printf("[LORA] Serial2 khởi tạo: %d baud, RX=%d, TX=%d\n",
                  LORA_BAUDRATE, LORA_RX_PIN, LORA_TX_PIN);

    // Khởi tạo WiFi Access Point (AP Mode) và Web Server cục bộ
    WiFi.mode(WIFI_AP);
    WiFi.softAP(AP_SSID, AP_PASSWORD);
    init_web_server();
    server.begin();
    Serial.println("------------------------------------------------------------");
    Serial.println("  [WIFI AP] Đã phát Access Point: " AP_SSID " (Pass: " AP_PASSWORD ")");
    Serial.printf("  [WEB LOCAL] Truy cập Dashboard tại: http://%s\n", WiFi.softAPIP().toString().c_str());
    Serial.println("------------------------------------------------------------");

    Serial.println("\n============================================================");
    if (g_slave_id == 3) {
        Serial.println("  >>> [TRẠNG THÁI BOOT]: DIP 3 ĐANG BẬT SẴN TRƯỚC KHI RESET!");
        Serial.println("  >>> GÁN SLAVE ID = 3 (PHÒNG 3: KHO HÀNG HÓA).");
        Serial.println("  >>> KẾT LUẬN: ĐÃ SẴN SÀNG TRUYỀN NHẬN MODBUS/LORA NGAY LẬP TỨC!");
    } else if (g_slave_id == 0) {
        Serial.println("  >>> [TRẠNG THÁI BOOT]: CÔNG TẮC CHƯA BẬT (TẤT CẢ ĐANG TẮT)!");
        Serial.println("  >>> GÁN SLAVE ID = 0.");
        Serial.println("  >>> KẾT LUẬN: KHÓA TRUYỀN LORA (Chỉ đo tại chỗ, không truyền Gateway).");
        Serial.println("  >>> HƯỚNG DẪN: Gạt công tắc DIP 3 lên bất cứ lúc nào để mở truyền ngay!");
    } else {
        Serial.printf("  >>> [TRẠNG THÁI BOOT]: DIP %d BẬT SẴN -> SLAVE ID = %d!\n", g_slave_id, g_slave_id);
    }
    Serial.println("============================================================\n");
}

// ============================================================================
// VÒNG LẶP CHÍNH LOOP
// ============================================================================
void loop() {
    // 0. Quét công tắc DIP tức thì mỗi 20ms (phản hồi siêu nhạy ngay khi gạt)
    static uint32_t last_dip_check = 0;
    if (millis() - last_dip_check >= 20) {
        last_dip_check = millis();
        update_dip_switch_status();
    }

    // Nháy LED chậm cảnh báo nếu CHƯA gạt công tắc (g_slave_id == 0)
    static uint32_t last_idle_blink = 0;
    if (g_slave_id == 0) {
        if (millis() - last_idle_blink > 600) {
            last_idle_blink = millis();
            digitalWrite(PIN_LED_STATUS, !digitalRead(PIN_LED_STATUS));
        }
    }

    // 1. Quản lý còi Buzzer (bíp phản hồi / báo động)
    buzzer_loop();

    // 2. Xử lý nút bấm cơ học BT3 tại chỗ (Bật/tắt Relay3 & Mute còi)
    handle_button();

    // 3. Đọc định kỳ các cảm biến (DHT11, MQ-2)
    read_sensors();

    // 4. Nhận và xử lý khung bản tin Modbus RTU từ LoRa (Gateway)
    // (Lưu ý: Nếu g_slave_id == 0 thì hàm này tự động KHÓA, KHÔNG phản hồi bất kỳ gì)
    handle_modbus_rtu();

    delay(5);
}
