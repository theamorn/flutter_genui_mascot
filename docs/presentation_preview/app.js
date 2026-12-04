// =========================================================================
// GDG DevFest Vientiane 2026 — Interactive HTML Slide Deck Controller
// =========================================================================

const slides = Array.from(document.querySelectorAll('.slide'));
let currentSlide = 0;

// ---- 1. Official DevFest 2026 Vector Lockup Injectors ----
function injectDevFestBrandVectors() {
  // { DevFest [Vientiane] } curly brace lockups
  document.querySelectorAll('.devfest-lockup').forEach((el) => {
    const braceColor = el.dataset.brace || '#FFD427';
    el.innerHTML = `
      <svg width="20" height="58" viewBox="0 0 22 64" fill="none">
        <path d="M19 4 H13 C9 4 7 6.5 7 11 V24 C7 27.5 5 29.5 2 31 V33 C5 34.5 7 36.5 7 40 V53 C7 57.5 9 60 13 60 H19 V52 H15 C14 52 13.5 51.3 13.5 50 V38 C13.5 34.5 12 33 9.5 32 C12 31 13.5 29.5 13.5 26 V14 C13.5 12.7 14 12 15 12 H19 V4 Z"
          fill="${braceColor}" stroke="#1E1E1E" stroke-width="2" stroke-linejoin="round"/>
      </svg>
      <div class="devfest-lockup-core">
        <span class="devfest-wordmark">DevFest</span>
        <span class="devfest-loc-pill">Vientiane</span>
      </div>
      <svg width="20" height="58" viewBox="0 0 22 64" fill="none">
        <path d="M3 4 H9 C13 4 15 6.5 15 11 V24 C15 27.5 17 29.5 20 31 V33 C17 34.5 15 36.5 15 40 V53 C15 57.5 13 60 9 60 H3 V52 H7 C8 52 8.5 51.3 8.5 50 V38 C8.5 34.5 10 33 12.5 32 C10 31 8.5 29.5 8.5 26 V14 C8.5 12.7 8 12 7 12 H3 V4 Z"
          fill="${braceColor}" stroke="#1E1E1E" stroke-width="2" stroke-linejoin="round"/>
      </svg>
    `;
  });

  // Official 4-color outlined GDG <> Google Developer Groups emblem
  const gdgSvg = (scale = 1) => `
    <svg width="${Math.round(52 * scale)}" height="${Math.round(28 * scale)}" viewBox="0 0 58 32" fill="none">
      <rect x="4" y="13" width="22" height="9" rx="4.5" transform="rotate(-38 4 13)" fill="#EA4335" stroke="#1E1E1E" stroke-width="2"/>
      <rect x="9" y="11" width="22" height="9" rx="4.5" transform="rotate(38 9 11)" fill="#4285F4" stroke="#1E1E1E" stroke-width="2"/>
      <rect x="33" y="21" width="22" height="9" rx="4.5" transform="rotate(-38 33 21)" fill="#F9AB00" stroke="#1E1E1E" stroke-width="2"/>
      <rect x="38" y="2" width="22" height="9" rx="4.5" transform="rotate(38 38 2)" fill="#34A853" stroke="#1E1E1E" stroke-width="2"/>
    </svg>
  `;

  document.querySelectorAll('[data-gdg-logo]').forEach((el) => {
    el.innerHTML = `
      ${gdgSvg(1)}
      <div style="font-size:11px; font-weight:700; line-height:1.15; color:var(--ink);">
        Google<br/>Developer<br/>Groups
      </div>
    `;
  });

  document.querySelectorAll('[data-gdg-logo-mini]').forEach((el) => {
    el.innerHTML = `<div style="display:flex;align-items:center;gap:6px;">${gdgSvg(0.68)}<span style="font-size:10px;font-weight:800;color:#1E1E1E;">GDG Vientiane</span></div>`;
  });

  // Deterministic crisp QR pattern SVG for Slide 16 preview
  const qrEl = document.getElementById('s16-qr-svg');
  if (qrEl) {
    let rects = '<rect width="29" height="29" fill="#FFFFFF"/>';
    const finder = (ox, oy) => {
      rects += `<rect x="${ox}" y="${oy}" width="7" height="7" fill="#1E1E1E"/>`;
      rects += `<rect x="${ox + 1}" y="${oy + 1}" width="5" height="5" fill="#FFFFFF"/>`;
      rects += `<rect x="${ox + 2}" y="${oy + 2}" width="3" height="3" fill="#1E1E1E"/>`;
    };
    finder(1, 1); finder(21, 1); finder(1, 21);
    let seed = 202607;
    for (let y = 1; y < 28; y++) {
      for (let x = 1; x < 28; x++) {
        const inFinder = (x < 9 && y < 9) || (x > 19 && y < 9) || (x < 9 && y > 19);
        if (inFinder) continue;
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        if ((seed % 10) < 4) {
          rects += `<rect x="${x}" y="${y}" width="1" height="1" fill="#1E1E1E"/>`;
        }
      }
    }
    qrEl.innerHTML = rects;
  }
}

// ---- 2. Responsive 16:9 Stage Scaling & Slide Navigation ----
function fitDeckToViewport() {
  const stage = document.getElementById('deck-stage');
  const scale = Math.min(window.innerWidth / 1280, window.innerHeight / 720);
  stage.style.transform = `scale(${scale})`;
}
window.addEventListener('resize', fitDeckToViewport);

function showSlide(index) {
  currentSlide = Math.max(0, Math.min(slides.length - 1, index));
  slides.forEach((s, i) => s.classList.toggle('active', i === currentSlide));
  document.getElementById('hud-counter').textContent =
    `${String(currentSlide + 1).padStart(2, '0')} / ${slides.length}`;
  updateNotesDrawer();
  renderGridThumbs();
}

function nextSlide() { showSlide(currentSlide + 1); }
function prevSlide() { showSlide(currentSlide - 1); }

function updateNotesDrawer() {
  const s = slides[currentSlide];
  document.getElementById('notes-slide-title').textContent =
    `SLIDE ${String(currentSlide + 1).padStart(2, '0')} · ${s.dataset.title || ''}`;
  document.getElementById('notes-slide-time').textContent = `⏱ ${s.dataset.time || ''}`;
  document.getElementById('notes-slide-body').textContent = s.dataset.notes || '';
}

function toggleNotes() {
  document.getElementById('notes-drawer').classList.toggle('open');
}

function toggleTheme() {
  const html = document.documentElement;
  const isDark = html.getAttribute('data-theme') === 'dark';
  html.setAttribute('data-theme', isDark ? 'light' : 'dark');
  document.getElementById('theme-btn').textContent = isDark ? '🌙 Dark (T)' : '☀️ Light (T)';
}

function renderGridThumbs() {
  const container = document.getElementById('grid-cards');
  if (!container) return;
  container.innerHTML = slides.map((s, i) => `
    <div class="grid-thumb ${i === currentSlide ? 'current' : ''}" onclick="showSlide(${i}); toggleGrid();">
      <div style="font-family:var(--font-mono); font-size:11px; color:#57CAFF; display:flex; justify-content:space-between;">
        <span>SLIDE ${String(i + 1).padStart(2, '0')}</span>
        <span>${s.dataset.time || ''}</span>
      </div>
      <div style="font-weight:800; font-size:15px; margin-top:6px;">${s.dataset.title}</div>
    </div>
  `).join('');
}

function toggleGrid() {
  renderGridThumbs();
  document.getElementById('grid-overlay').classList.toggle('open');
}

// Keyboard guard: NEVER hijack keys when typing in an input/textarea!
window.addEventListener('keydown', (e) => {
  const tag = (document.activeElement && document.activeElement.tagName || '').toLowerCase();
  if (tag === 'input' || tag === 'textarea') return;
  if (e.key === 'ArrowRight' || e.key === ' ' || e.key === 'PageDown') {
    e.preventDefault();
    nextSlide();
  } else if (e.key === 'ArrowLeft' || e.key === 'PageUp') {
    e.preventDefault();
    prevSlide();
  } else if (e.key.toLowerCase() === 'n') {
    toggleNotes();
  } else if (e.key.toLowerCase() === 'g') {
    toggleGrid();
  } else if (e.key.toLowerCase() === 't') {
    toggleTheme();
  } else if (e.key === 'Escape') {
    document.getElementById('grid-overlay').classList.remove('open');
    document.getElementById('notes-drawer').classList.remove('open');
  }
});

// ---- 3. Slide 5: Interactive Wall of Text <-> A2UI Radial Gauge ----
let s5IsA2ui = false;
let s5Limit = 500;
const s5Spent = 170;

function toggleSlide5Mode() {
  s5IsA2ui = !s5IsA2ui;
  document.getElementById('s5-wall-view').style.display = s5IsA2ui ? 'none' : 'block';
  document.getElementById('s5-a2ui-view').style.display = s5IsA2ui ? 'flex' : 'none';
  const btn = document.getElementById('s5-toggle-btn');
  if (btn) {
    btn.textContent = s5IsA2ui
      ? '↺ Reset to Chat Wall'
      : '✨ Preview A2UI Widget →';
  }
  const tab = document.getElementById('s5-tab-label');
  tab.style.background = s5IsA2ui ? '#CCF6C5' : '#F8D8D8';
  tab.innerHTML = s5IsA2ui
    ? '<span class="live-dot"></span> A2UI v1.0 · LIVE FLUTTER WIDGET'
    : '<span class="live-dot"></span> TRADITIONAL CHAT WALL';
  updateSlide5Gauge();
}

function stepBudget(delta) {
  s5Limit = Math.max(180, Math.min(1000, s5Limit + delta));
  updateSlide5Gauge();
}

function updateSlide5Gauge() {
  const ratio = Math.min(1, s5Spent / s5Limit);
  const left = Math.max(0, s5Limit - s5Spent);
  const pct = Math.round(ratio * 100);
  const color = ratio < 0.45 ? '#34D399' : (ratio < 0.80 ? '#FBBF24' : '#F87171');
  const status = ratio < 0.45 ? 'ON BUDGET' : (ratio < 0.80 ? 'WATCH PACE' : 'NEAR LIMIT');
  const arc = document.getElementById('s5-gauge-arc');
  const circ = 477.5;
  arc.style.strokeDashoffset = (circ * (1 - ratio)).toFixed(1);
  arc.style.stroke = color;
  document.getElementById('s5-remaining').textContent = `฿${left}`;
  document.getElementById('s5-remaining').style.color = color;
  document.getElementById('s5-limit-val').textContent = `฿${s5Limit}`;
  const pill = document.getElementById('s5-status-pill');
  pill.textContent = `${pct}% USED · ${status}`;
  pill.style.color = color;
  pill.style.borderColor = color;
}

// ---- 4. Slide 9: Interactive 4-Tab Charts Stage ----
let s9SelectedFlow = 'Savings';
let s9BurnDay = 18;
let s9SelectedStock = 'GOOG';

function selectS9Tab(tab, btn) {
  document.querySelectorAll('#slide-9 .stage-tab-btn').forEach((b) => b.classList.remove('active'));
  if (btn) btn.classList.add('active');
  const host = document.getElementById('s9-content');
  if (tab === 'text') {
    host.innerHTML = `
      <div style="display:flex; flex-direction:column; gap:14px; max-width:560px; margin:0 auto;">
        <div style="align-self:flex-end; background:#4285F4; padding:10px 16px; border-radius:18px 18px 4px 18px; font-weight:700;">
          Hi! How am I doing financially today?
        </div>
        <div style="background:#161F30; border:1px solid #2A3852; padding:18px 20px; border-radius:18px 18px 18px 4px; line-height:1.58; font-size:15px;">
          <div style="font-family:var(--font-mono); font-size:11px; color:#5CDB6D; margin-bottom:8px;">LEVEL 0 · CONVERSATIONAL TEXT (NO FORCED WIDGET)</div>
          You're having a super solid week, Bank! You have <strong>฿330</strong> left for dinner tonight, your monthly spend is right on track at <strong>฿12,000 / ฿15,000</strong>, and your <strong>Phuket Trip</strong> fund just hit <strong>60%</strong>. Want to inspect any category visually?
        </div>
      </div>
    `;
  } else if (tab === 'sankey') {
    const flows = [
      { name: 'Savings', val: 9000, pct: '30%', color: '#34D399', y: 40 },
      { name: 'Housing', val: 10500, pct: '35%', color: '#57CAFF', y: 112 },
      { name: 'Food & Coffee', val: 6000, pct: '20%', color: '#FFD427', y: 184 },
      { name: 'Invest', val: 4500, pct: '15%', color: '#FF7DAF', y: 248 },
    ];
    host.innerHTML = `
      <div style="display:flex; justify-content:space-between; align-items:center; margin-bottom:10px;">
        <div style="font-weight:800; font-size:18px;">Monthly Salary Cashflow (฿30,000)</div>
        <span style="font-family:var(--font-mono); font-size:12px; color:#57CAFF;">Tap any category ribbon</span>
      </div>
      <svg width="100%" height="285" viewBox="0 0 640 285">
        <rect x="10" y="34" width="96" height="218" rx="14" fill="#1E293B" stroke="#57CAFF" stroke-width="2"/>
        <text x="58" y="138" fill="#F8FAFC" font-size="13" font-weight="800" text-anchor="middle">INCOME</text>
        <text x="58" y="160" fill="#57CAFF" font-size="15" font-weight="800" text-anchor="middle">฿30,000</text>
        ${flows.map((f) => {
          const active = s9SelectedFlow === f.name;
          return `
            <path d="M106 140 C260 140, 320 ${f.y + 18}, 450 ${f.y + 18}"
              stroke="${f.color}" stroke-width="${active ? 22 : 12}" stroke-opacity="${active ? 0.85 : 0.28}" fill="none" style="cursor:pointer;"
              onclick="s9SelectedFlow='${f.name}'; selectS9Tab('sankey')"/>
            <g style="cursor:pointer;" onclick="s9SelectedFlow='${f.name}'; selectS9Tab('sankey')">
              <rect x="452" y="${f.y - 2}" width="176" height="40" rx="11" fill="${active ? f.color : '#161B22'}" stroke="${f.color}" stroke-width="2"/>
              <text x="466" y="${f.y + 22}" fill="${active ? '#0D1117' : '#F8FAFC'}" font-size="13" font-weight="800">${f.name}</text>
              <text x="614" y="${f.y + 22}" fill="${active ? '#0D1117' : f.color}" font-size="13" font-weight="800" text-anchor="end">฿${f.val.toLocaleString()} (${f.pct})</text>
            </g>
          `;
        }).join('')}
      </svg>
    `;
  } else if (tab === 'burn') {
    const spent = Math.round(450 + s9BurnDay * 440);
    const ideal = Math.round((s9BurnDay / 30) * 15000);
    const diff = ideal - spent;
    host.innerHTML = `
      <div style="display:flex; justify-content:space-between; align-items:center; margin-bottom:12px;">
        <div>
          <div style="font-weight:800; font-size:18px;">Monthly Burn-Rate Forecast</div>
          <div style="font-family:var(--font-mono); font-size:12px; color:#94A3B8;">Day ${s9BurnDay} of 30 · Budget ฿15,000</div>
        </div>
        <div style="background:#162436; border:1px solid #34D399; padding:8px 14px; border-radius:12px; font-family:var(--font-mono); font-size:13px; color:#34D399;">
          Spent ฿${spent.toLocaleString()} (${diff >= 0 ? '฿' + diff + ' under pace' : '฿' + (-diff) + ' over'})
        </div>
      </div>
      <svg width="100%" height="210" viewBox="0 0 640 210">
        <line x1="20" y1="185" x2="620" y2="25" stroke="#475569" stroke-width="2" stroke-dasharray="6 6"/>
        <path d="M20 185 Q180 148 330 105 T620 42" stroke="#57CAFF" stroke-width="4" fill="none"/>
        <circle cx="${20 + (s9BurnDay / 30) * 600}" cy="${185 - (spent / 16000) * 160}" r="8" fill="#FFD427" stroke="#1E1E1E" stroke-width="2.5"/>
      </svg>
      <div style="display:flex; align-items:center; gap:12px; margin-top:6px;">
        <span style="font-family:var(--font-mono); font-size:12px; color:#94A3B8;">Scrub Day:</span>
        <input type="range" min="1" max="30" value="${s9BurnDay}" oninput="s9BurnDay=+this.value; selectS9Tab('burn')" style="flex:1; accent-color:#57CAFF;"/>
      </div>
    `;
  } else if (tab === 'donut') {
    const isGoog = s9SelectedStock === 'GOOG';
    host.innerHTML = `
      <div style="display:grid; grid-template-columns: 230px 1fr; gap:26px; align-items:center;">
        <div style="position:relative; width:210px; height:210px; margin:0 auto;">
          <svg width="210" height="210" viewBox="0 0 210 210" style="transform:rotate(-90deg);">
            <circle cx="105" cy="105" r="78" stroke="#4285F4" stroke-width="${isGoog ? 28 : 20}" fill="none" stroke-dasharray="285 490" style="cursor:pointer;transition:all 0.25s;" onclick="s9SelectedStock='GOOG'; selectS9Tab('donut')"/>
            <circle cx="105" cy="105" r="78" stroke="#34D399" stroke-width="${!isGoog ? 28 : 20}" fill="none" stroke-dasharray="205 490" stroke-dashoffset="-288" style="cursor:pointer;transition:all 0.25s;" onclick="s9SelectedStock='AAPL'; selectS9Tab('donut')"/>
          </svg>
          <div style="position:absolute; inset:0; display:flex; flex-direction:column; align-items:center; justify-content:center;">
            <div style="font-family:var(--font-mono); font-size:12px; color:#94A3B8;">${s9SelectedStock}</div>
            <div style="font-size:28px; font-weight:800; color:${isGoog ? '#57CAFF' : '#34D399'};">${isGoog ? '58%' : '42%'}</div>
          </div>
        </div>
        <div style="display:flex; flex-direction:column; gap:12px;">
          <div onclick="s9SelectedStock='GOOG'; selectS9Tab('donut')" style="cursor:pointer; padding:14px 16px; border-radius:14px; background:${isGoog ? '#1D3352' : '#161B22'}; border:2px solid ${isGoog ? '#57CAFF' : '#30363D'}; display:flex; justify-content:space-between; align-items:center;">
            <div><div style="font-weight:800; font-size:17px;">GOOG · Alphabet</div><div style="font-family:var(--font-mono); font-size:12px; color:#5CDB6D;">+4.82% this month</div></div>
            <div style="font-family:var(--font-mono); font-size:18px; font-weight:800;">฿58,000</div>
          </div>
          <div onclick="s9SelectedStock='AAPL'; selectS9Tab('donut')" style="cursor:pointer; padding:14px 16px; border-radius:14px; background:${!isGoog ? '#133329' : '#161B22'}; border:2px solid ${!isGoog ? '#34D399' : '#30363D'}; display:flex; justify-content:space-between; align-items:center;">
            <div><div style="font-weight:800; font-size:17px;">AAPL · Apple Inc.</div><div style="font-family:var(--font-mono); font-size:12px; color:#5CDB6D;">+2.14% this month</div></div>
            <div style="font-family:var(--font-mono); font-size:18px; font-weight:800;">฿42,000</div>
          </div>
        </div>
      </div>
    `;
  }
}

// ---- 5. Slide 10: Sinouk Coffee Selfie & Holo Slip ----
function s10LoadSample() {
  document.getElementById('s10-selfie-status').innerHTML =
    '<span style="color:#5CDB6D;">✓ Stage Sample Selfie attached (1-click macOS safe)</span>';
}
function s10PickFile(e) {
  const f = e.target.files && e.target.files[0];
  if (f) {
    document.getElementById('s10-selfie-status').innerHTML =
      `<span style="color:#5CDB6D;">✓ Picked photo: ${f.name}</span>`;
  }
}
function s10Generate() {
  const img = document.getElementById('s10-result-img');
  const badge = document.getElementById('s10-result-badge');
  badge.innerHTML = '✨ Blending with<br/>gemini-nano-banana...';
  setTimeout(() => {
    img.style.opacity = '1';
    img.style.filter = 'none';
    badge.style.display = 'none';
  }, 550);
}

// ---- 6. Slide 11: Verlet Pendulum Lanyard + Confetti ----
let lAngle = 0, lVel = 0, lClaimed = false;
let confettiParts = [];

function flickLanyard(impulse = 22) {
  lVel += (Math.random() > 0.5 ? 1 : -1) * impulse;
}
function claimLanyard() {
  lClaimed = !lClaimed;
  const badge = document.getElementById('s11-badge');
  badge.classList.toggle('claimed', lClaimed);
  document.getElementById('s11-badge-sub').textContent =
    lClaimed ? '★ CLAIMED! GOLD TIER ★' : 'TAP TO CLAIM REWARD';
  flickLanyard(16);
  if (lClaimed) {
    const colors = ['#FFD427', '#57CAFF', '#FF7DAF', '#5CDB6D', '#FFFFFF'];
    for (let i = 0; i < 65; i++) {
      confettiParts.push({
        x: 380, y: 240,
        vx: (Math.random() - 0.5) * 12,
        vy: -4 - Math.random() * 9,
        color: colors[i % colors.length],
        size: 5 + Math.random() * 5,
        life: 1.0,
      });
    }
  }
}

function tickLanyard() {
  // Simple damped spring pendulum
  const k = 0.045, damp = 0.94;
  lVel += -k * lAngle;
  lVel *= damp;
  lAngle += lVel;
  const pivot = document.getElementById('s11-pivot');
  if (pivot) pivot.style.transform = `rotate(${lAngle.toFixed(2)}deg)`;

  const c = document.getElementById('s11-confetti');
  if (c && confettiParts.length > 0) {
    const ctx = c.getContext('2d');
    ctx.clearRect(0, 0, c.width, c.height);
    confettiParts.forEach((p) => {
      p.x += p.vx; p.y += p.vy; p.vy += 0.25; p.life -= 0.015;
      ctx.globalAlpha = Math.max(0, p.life);
      ctx.fillStyle = p.color;
      ctx.fillRect(p.x, p.y, p.size, p.size * 0.6);
    });
    ctx.globalAlpha = 1;
    confettiParts = confettiParts.filter((p) => p.life > 0);
  }
  requestAnimationFrame(tickLanyard);
}

// ---- 7. Slide 12: 3D Headphones Interactive Drag Orbit ----
let s12Yaw = 24, s12Dragging = false, s12StartX = 0;
function initSlide12Orbit() {
  const zone = document.getElementById('s12-orbit-zone');
  const model = document.getElementById('s12-headphones');
  if (!zone || !model) return;
  zone.addEventListener('pointerdown', (e) => { s12Dragging = true; s12StartX = e.clientX; });
  window.addEventListener('pointerup', () => { s12Dragging = false; });
  window.addEventListener('pointermove', (e) => {
    if (!s12Dragging) return;
    s12Yaw = (s12Yaw + (e.clientX - s12StartX) * 0.6 + 360) % 360;
    s12StartX = e.clientX;
    const tilt = Math.sin(s12Yaw * Math.PI / 180) * 28;
    const scaleX = 0.72 + 0.28 * Math.abs(Math.cos(s12Yaw * Math.PI / 180));
    model.style.transform = `perspective(700px) rotateY(${tilt}deg) scaleX(${scaleX.toFixed(2)})`;
    document.getElementById('s12-angle').textContent = `YAW ${Math.round(s12Yaw)}°`;
  });
}

// ---- 8. Slide 13 & Slide 16: Animated Tropical Island + Fireworks Canvases ----
let s13Quality = 'normal';
let s13Baht = 12000;
let s13WasAbove75 = false;
let s13Sparks = [];
let s16Sparks = [];

function toggleSlide13Expand() {
  const slide = document.getElementById('slide-13');
  const expanded = slide.classList.toggle('island-expanded');
  document.getElementById('s13-expand-btn').textContent = expanded ? '↙ Exit Fullscreen' : '⛶ Expand Fullscreen';
}

function setS13Quality(q, btn) {
  s13Quality = q;
  document.querySelectorAll('#slide-13 .stage-tab-btn').forEach((b) => b.classList.remove('active'));
  if (btn) btn.classList.add('active');
}

function onS13Slider(val) {
  s13Baht = Number(val);
  const pct = Math.round((s13Baht / 20000) * 100);
  document.getElementById('s13-baht').textContent = `฿${s13Baht.toLocaleString()}`;
  document.getElementById('s13-pct').textContent = `${pct}%`;
  document.getElementById('s13-bomb-lbl').textContent = `฿${s13Baht.toLocaleString()}`;
  if (pct >= 75 && !s13WasAbove75) {
    s13WasAbove75 = true;
    fireS13Bomb();
  } else if (pct < 75) {
    s13WasAbove75 = false;
  }
}

function spawnFireworkBurst(list, cx, cy, label) {
  const colors = ['#FFD427', '#FF7DAF', '#57CAFF', '#5CDB6D', '#FFFFFF'];
  for (let i = 0; i < 95; i++) {
    const a = (Math.PI * 2 * i) / 95 + Math.random() * 0.2;
    const sp = 1.6 + Math.random() * 5.2;
    list.push({
      x: cx, y: cy,
      vx: Math.cos(a) * sp,
      vy: Math.sin(a) * sp - 1.2,
      color: colors[i % colors.length],
      life: 1.0,
      text: i === 0 ? label : null,
    });
  }
}
function fireS13Bomb() {
  spawnFireworkBurst(s13Sparks, 450, 145, `฿${s13Baht.toLocaleString()}`);
}
function fireClosingEncore() {
  spawnFireworkBurst(s16Sparks, 760, 195, '฿20,000');
  setTimeout(() => spawnFireworkBurst(s16Sparks, 960, 155, '🌴 PHUKET!'), 260);
}

function drawTropicalIsland(canvas, t, quality, sunsetBlend, sparks, bannerText, isClosing) {
  if (!canvas) return;
  const ctx = canvas.getContext('2d');
  const w = canvas.width, h = canvas.height;
  ctx.clearRect(0, 0, w, h);

  // Sky gradient shifts smoothly from Normal -> Realistic golden hour
  const sky = ctx.createLinearGradient(0, 0, 0, h * 0.62);
  if (quality === 'normal') {
    sky.addColorStop(0, '#3B82F6'); sky.addColorStop(1, '#93C5FD');
  } else if (sunsetBlend > 0.5 || isClosing) {
    sky.addColorStop(0, '#1B2A52');
    sky.addColorStop(0.45, '#B45309');
    sky.addColorStop(0.85, '#F59E0B');
    sky.addColorStop(1, '#FDE68A');
  } else if (quality === 'realistic') {
    sky.addColorStop(0, '#0F4C81');
    sky.addColorStop(0.55, '#38BDF8');
    sky.addColorStop(0.88, '#FDE68A');
    sky.addColorStop(1, '#FDBA74');
  } else {
    sky.addColorStop(0, '#1D4ED8'); sky.addColorStop(1, '#7DD3FC');
  }
  ctx.fillStyle = sky;
  ctx.fillRect(0, 0, w, h * 0.62);

  // Sun glow
  const sunX = isClosing ? w * 0.68 : w * 0.58;
  const sunY = isClosing ? h * 0.44 : h * 0.34;
  const sunGrad = ctx.createRadialGradient(sunX, sunY, 8, sunX, sunY, quality === 'realistic' || isClosing ? 190 : 80);
  sunGrad.addColorStop(0, 'rgba(255,250,220,0.95)');
  sunGrad.addColorStop(0.35, 'rgba(255,200,95,0.45)');
  sunGrad.addColorStop(1, 'rgba(255,160,60,0)');
  ctx.fillStyle = sunGrad;
  ctx.beginPath(); ctx.arc(sunX, sunY, 190, 0, Math.PI * 2); ctx.fill();

  // Ocean waves
  const sea = ctx.createLinearGradient(0, h * 0.58, 0, h);
  if (isClosing || sunsetBlend > 0.5) {
    sea.addColorStop(0, '#D97706'); sea.addColorStop(0.3, '#0F766E'); sea.addColorStop(1, '#082F49');
  } else if (quality === 'realistic') {
    sea.addColorStop(0, '#0284C7'); sea.addColorStop(0.45, '#0D9488'); sea.addColorStop(1, '#064E3B');
  } else {
    sea.addColorStop(0, '#0EA5E9'); sea.addColorStop(1, '#1E40AF');
  }
  ctx.fillStyle = sea;
  ctx.fillRect(0, h * 0.58, w, h * 0.42);

  // Animated specular sun glitter on water
  ctx.fillStyle = 'rgba(255, 240, 190, 0.34)';
  for (let i = 0; i < 18; i++) {
    const wy = h * 0.60 + i * 15;
    const sw = 24 + Math.sin(t * 2.2 + i) * 18 + i * 3;
    const wx = sunX - sw / 2 + Math.sin(t * 1.4 + i * 0.7) * 14;
    ctx.fillRect(wx, wy, sw, 3);
  }

  // Sculpted Island Silhouette
  const cx = isClosing ? w * 0.66 : w * 0.5;
  const cy = h * 0.62;
  ctx.fillStyle = quality === 'realistic' || isClosing ? '#D6B178' : '#EAB308';
  ctx.beginPath();
  ctx.ellipse(cx, cy + 8, 220, 42, 0, Math.PI, Math.PI * 2);
  ctx.fill();
  ctx.fillStyle = quality === 'realistic' || isClosing ? '#166534' : '#22C55E';
  ctx.beginPath();
  ctx.ellipse(cx - 10, cy - 2, 165, 36, 0, Math.PI, Math.PI * 2);
  ctx.fill();

  // Swaying Coconut Palms
  const drawPalm = (px, py, lean, hLen) => {
    const sway = Math.sin(t * 1.8 + px * 0.02) * 8;
    const tx = px + lean + sway, ty = py - hLen;
    ctx.strokeStyle = '#4A2E1B';
    ctx.lineWidth = 9;
    ctx.lineCap = 'round';
    ctx.beginPath();
    ctx.moveTo(px, py);
    ctx.quadraticCurveTo(px + lean * 0.3, py - hLen * 0.55, tx, ty);
    ctx.stroke();
    ctx.strokeStyle = '#15803D';
    ctx.lineWidth = 4.5;
    for (let f = -2; f <= 2; f++) {
      const ang = -Math.PI / 2 + f * 0.52 + sway * 0.015;
      ctx.beginPath();
      ctx.moveTo(tx, ty);
      ctx.quadraticCurveTo(tx + Math.cos(ang) * 38, ty + Math.sin(ang) * 32 - 12,
        tx + Math.cos(ang) * 68, ty + Math.sin(ang) * 34 + 22);
      ctx.stroke();
    }
  };
  drawPalm(cx - 95, cy - 10, -28, 128);
  drawPalm(cx - 48, cy - 18, -10, 148);
  drawPalm(cx + 88, cy - 12, 30, 122);

  // Waving 3D Cloth Savings Banner
  const bx = cx + 12, by = cy - 68;
  ctx.strokeStyle = '#E2E8F0'; ctx.lineWidth = 3;
  ctx.beginPath(); ctx.moveTo(bx, cy - 12); ctx.lineTo(bx, by); ctx.stroke();
  const wave = Math.sin(t * 4.2) * 4;
  ctx.fillStyle = '#0F172A';
  ctx.strokeStyle = '#FFD427'; ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.roundRect(bx + 2, by + wave * 0.3, 124, 34, 6);
  ctx.fill(); ctx.stroke();
  ctx.fillStyle = '#FFD427';
  ctx.font = 'bold 12px monospace';
  ctx.fillText(bannerText, bx + 11, by + 21 + wave * 0.3);

  // Fireworks sparks + giant ฿X Sky Number
  for (let i = sparks.length - 1; i >= 0; i--) {
    const p = sparks[i];
    p.x += p.vx; p.y += p.vy; p.vy += 0.07; p.life -= 0.014;
    if (p.life <= 0) { sparks.splice(i, 1); continue; }
    if (p.text) {
      ctx.save();
      ctx.globalAlpha = Math.min(1, p.life * 1.4);
      ctx.font = '800 46px sans-serif';
      ctx.textAlign = 'center';
      ctx.fillStyle = '#FFD427';
      ctx.shadowColor = '#F97316';
      ctx.shadowBlur = 22;
      ctx.fillText(p.text, p.x, p.y - 12);
      ctx.restore();
    } else {
      ctx.globalAlpha = p.life;
      ctx.fillStyle = p.color;
      ctx.beginPath();
      ctx.arc(p.x, p.y, 3.2, 0, Math.PI * 2);
      ctx.fill();
    }
  }
  ctx.globalAlpha = 1;
}

function tickIslands(now) {
  const t = now * 0.001;
  if (currentSlide === 14) {
    drawTropicalIsland(
      document.getElementById('s13-island-canvas'),
      t, s13Quality, s13Baht / 20000, s13Sparks, `SAVING ฿${s13Baht.toLocaleString()}`, false
    );
  } else if (currentSlide === 17) {
    drawTropicalIsland(
      document.getElementById('closing-canvas'),
      t, 'realistic', 1.0, s16Sparks, 'SAVING ฿20,000', true
    );
  }
  requestAnimationFrame(tickIslands);
}

// ---- 9. Slide 14: Interactive Full Chat Playground ----
const s14Replies = {
  text: 'You have ฿330 left for dinner tonight, monthly pace is ฿12,000 / ฿15,000, and Phuket Trip is at 60%!',
  balance: '📊 [A2UI: DailyBalanceWidget] 34% used · ฿330 left for dinner · ON BUDGET',
  sankey: '🌊 [A2UI: CashflowSankeyWidget] ฿30,000 → Savings 30% · Housing 35% · Food 20% · Invest 15%',
  slip: '☕ [A2UI: MascotSlipWidget] Sinouk Coffee · ฿85 · Coffee — ready to blend selfie & holo foil!',
  lanyard: '🏅 [A2UI: RecommendExpenseWidget] Flame 2D Verlet Holo Lanyard unlocked (+฿2,000 SAVE2000)',
  headphones: '🎧 [A2UI: ProductShoppingWidget] Live 3D Nimbus One Headphones (฿8,990 · Orbit 360°)',
  island: '🏝️ [A2UI: SavingsIsland3DWidget] Realistic 3D Phuket Island (฿12,000 / ฿20,000 · Slide >75% for ฿X Fireworks!)',
};

function sendS14Chip(prompt, key) {
  const box = document.getElementById('s14-messages');
  box.innerHTML += `<div class="chat-bubble user">${prompt}</div>`;
  const reply = s14Replies[key] || s14Replies.text;
  setTimeout(() => {
    box.innerHTML += `<div class="chat-bubble ai">${reply}</div>`;
    box.scrollTop = box.scrollHeight;
  }, 180);
}

function sendS14Typed() {
  const input = document.getElementById('s14-input');
  const txt = input.value.trim();
  if (!txt) return;
  input.value = '';
  const low = txt.toLowerCase();
  const key = low.includes('island') || low.includes('phuket') ? 'island'
    : low.includes('coffee') || low.includes('sinouk') ? 'slip'
    : low.includes('headphone') ? 'headphones'
    : low.includes('reward') || low.includes('bonus') ? 'lanyard'
    : low.includes('cashflow') || low.includes('salary') ? 'sankey'
    : low.includes('dinner') || low.includes('balance') ? 'balance' : 'text';
  sendS14Chip(txt, key);
}

function resetS14Chat() {
  document.getElementById('s14-messages').innerHTML =
    '<div class="chat-bubble ai">Hi Bank! Ask me about your budget, cashflow, Sinouk Coffee slip, or Phuket 3D island.</div>';
}

// ---- Boot ----
injectDevFestBrandVectors();
fitDeckToViewport();
selectS9Tab('text');
initSlide12Orbit();
showSlide(0);
requestAnimationFrame(tickLanyard);
requestAnimationFrame(tickIslands);
