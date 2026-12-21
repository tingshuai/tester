<script setup>
import { computed, ref, onMounted } from 'vue'
import { createClient } from '@supabase/supabase-js'
import { ArrowLeft, ArrowRight, Check, ChevronRight, Compass, Feather, Heart, Moon, RotateCcw, Share2, Shield, Sparkles, Sun } from 'lucide-vue-next'
import { dimensions, people, questionPool } from './data.js'
import portraitAtlas from './assets/wuxia-character-atlas.png'

const stage = ref('home')
const current = ref(0)
const answers = ref(JSON.parse(localStorage.getItem('jianghu-answers') || '[]'))
const questionIndices = ref([])
const activeQuestions = computed(() => questionIndices.value.map(index => questionPool[index]).filter(Boolean))
const questionCount = 15
const result = ref(null)
const consent = ref(false)
const copied = ref(false)
const loading = ref(false)
const shareFile = ref(null)
const giftImages = ref({})
const giftBusy = ref('')
const giftError = ref('')
const giftOptions = [
  { id: 'red-envelope', title: '江湖红包封面', description: '带上匹配人物和专属贺词，可保存后用于微信自制红包封面。' },
  { id: 'phone-wallpaper', title: '手机壁纸', description: '竖屏高清壁纸，把你的江湖知己设为锁屏。' },
  { id: 'desktop-wallpaper', title: '电脑壁纸', description: '宽屏高清壁纸，留一方江湖在桌面。' },
]
const theme = ref(localStorage.getItem('jianghu-theme') || 'system')
const systemDark = ref(false)
const activeTheme = computed(() => theme.value === 'system' ? (systemDark.value ? 'dark' : 'light') : theme.value)
const themeLabel = computed(() => theme.value === 'system' ? '跟随系统' : theme.value === 'dark' ? '深色模式' : '浅色模式')
const progress = computed(() => Math.round(((current.value + (answers.value[current.value] !== undefined ? 1 : 0)) / questionCount) * 100))
const selected = computed(() => answers.value[current.value])
const sbUrl = import.meta.env.VITE_SUPABASE_URL
const sbKey = import.meta.env.VITE_SUPABASE_ANON_KEY
const supabase = sbUrl && sbKey ? createClient(sbUrl, sbKey) : null

onMounted(() => {
  const savedQuestionIndices = JSON.parse(localStorage.getItem('jianghu-question-set') || 'null')
  if (Array.isArray(savedQuestionIndices) && savedQuestionIndices.length === questionCount && savedQuestionIndices.every(index => Number.isInteger(index) && index >= 0 && index < questionPool.length) && new Set(savedQuestionIndices).size === questionCount) {
    questionIndices.value = savedQuestionIndices
  }
  const saved = localStorage.getItem('jianghu-result')
  if (saved) {
    const restored = JSON.parse(saved)
    result.value = {
      ...restored,
      person: people.find(person => person.id === restored.person?.id) || restored.person,
      runnerUp: people.find(person => person.id === restored.runnerUp?.id) || restored.runnerUp,
    }
  }
  const query = window.matchMedia('(prefers-color-scheme: dark)')
  systemDark.value = query.matches
  query.addEventListener('change', event => { systemDark.value = event.matches })
})

function cycleTheme() {
  theme.value = theme.value === 'system' ? 'light' : theme.value === 'light' ? 'dark' : 'system'
  localStorage.setItem('jianghu-theme', theme.value)
}
function shuffled(items) {
  const copy = [...items]
  for (let i = copy.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1))
    ;[copy[i], copy[j]] = [copy[j], copy[i]]
  }
  return copy
}
function makeQuestionSet() {
  const groups = Object.fromEntries(dimensions.map(dimension => [dimension, []]))
  questionPool.forEach((question, index) => groups[question.dimension]?.push(index))
  const extraDimensions = new Set(shuffled(dimensions).slice(0, 3))
  const picked = dimensions.flatMap(dimension => shuffled(groups[dimension]).slice(0, extraDimensions.has(dimension) ? 3 : 2))
  return shuffled(picked)
}
function start() {
  clearGiftImages()
  answers.value = []; current.value = 0; result.value = null
  questionIndices.value = makeQuestionSet()
  localStorage.setItem('jianghu-question-set', JSON.stringify(questionIndices.value))
  stage.value = 'quiz'; localStorage.removeItem('jianghu-answers')
}
function choose(index) {
  answers.value[current.value] = index
  localStorage.setItem('jianghu-answers', JSON.stringify(answers.value))
}
function back() { if (current.value > 0) current.value--; else stage.value = 'home' }
function next() { if (selected.value === undefined) return; if (current.value < activeQuestions.value.length - 1) current.value++; else finish() }
function saveShareImage(blob, filename) {
  const objectUrl = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.download = filename
  link.href = objectUrl
  link.click()
  setTimeout(() => URL.revokeObjectURL(objectUrl), 1500)
}
let atlasImagePromise
function loadAtlasImage() {
  if (!atlasImagePromise) {
    atlasImagePromise = new Promise((resolve, reject) => {
      const image = new Image()
      image.onload = () => resolve(image)
      image.onerror = reject
      image.src = portraitAtlas
    })
  }
  return atlasImagePromise
}
function drawPortrait(ctx, image, person, x, y, width, height) {
  const cellWidth = image.naturalWidth / 4
  const cellHeight = image.naturalHeight / 6
  const col = person.atlasIndex % 4
  const row = Math.floor(person.atlasIndex / 4)
  // Crop the atlas number and gold grid so exported art contains only the portrait.
  const cropWidth = cellWidth * .82
  const cropHeight = cellHeight * .82
  const sx = col * cellWidth + cellWidth * .09
  const sy = row * cellHeight + cellHeight * .09
  ctx.drawImage(image, sx, sy, cropWidth, cropHeight, x, y, width, height)
}
function drawMountainLine(ctx, x, y, width, height, color, shift = 0) {
  ctx.beginPath()
  ctx.moveTo(x, y + height)
  ctx.lineTo(x, y + height * .58)
  ctx.lineTo(x + width * .2, y + height * .25 + shift)
  ctx.lineTo(x + width * .36, y + height * .57)
  ctx.lineTo(x + width * .58, y + height * .12 - shift)
  ctx.lineTo(x + width * .77, y + height * .61)
  ctx.lineTo(x + width, y + height * .35)
  ctx.lineTo(x + width, y + height)
  ctx.closePath()
  ctx.fillStyle = color
  ctx.fill()
}
function drawGiftFrame(ctx, width, height, color = '#e6c891', inset = 30) {
  ctx.strokeStyle = color
  ctx.lineWidth = 3
  ctx.strokeRect(inset, inset, width - inset * 2, height - inset * 2)
  ctx.lineWidth = 1
  ctx.strokeRect(inset + 10, inset + 10, width - inset * 2 - 20, height - inset * 2 - 20)
}
function getGreeting(person) {
  const byArchetype = {
    '沉静谋主': '愿你胸有丘壑，步步从容。', '赤诚少年': '愿你心怀热望，前路明亮。', '灵动通透': '愿你自在如风，常有知己。',
    '温厚担当': '愿你所行皆坦荡，所遇皆温暖。', '明快勇敢': '愿你心有热爱，所向皆有回响。', '清冷坚定': '愿你从容坚定，岁岁平安。',
    '清醒温柔': '愿你心有清风，身边常有暖意。', '明艳自持': '愿你自在江湖，也有人懂你。', '通透自持': '愿你历尽山海，仍有好梦。',
    '热忱正直': '愿你赤诚依旧，所行皆有光。', '孤勇专注': '愿你心有所向，步履有力量。', '烈焰野心': '愿你心中有火，前路有光。',
    '厚道有担当': '愿你心有大义，也有人护你。', '狂放深情': '愿你自在逐风，所爱皆相伴。', '豪迈任侠': '愿你仗剑天涯，归来仍有故人。',
    '潇洒不羁': '愿你笑看江湖，常有良朋。', '灵心巧思': '愿你玲珑自在，所想皆成。', '清冷自持': '愿你心境澄明，自在安宁。',
    '明锐果决': '愿你所念皆明，所行皆顺。', '从容坚定': '愿你温柔有度，坚定有光。',
  }
  return byArchetype[person.archetype] || '愿你自在江湖，心中常有暖意。'
}
function drawWrapped(ctx, text, x, y, maxWidth, lineHeight, maxLines = 3) {
  let line = ''
  let lines = []
  for (const char of text) {
    const candidate = line + char
    if (line && ctx.measureText(candidate).width > maxWidth) { lines.push(line); line = char } else line = candidate
  }
  if (line) lines.push(line)
  if (lines.length > maxLines) lines = lines.slice(0, maxLines)
  lines.forEach((value, index) => ctx.fillText(value, x, y + index * lineHeight))
}
async function createGiftBlob(kind) {
  const person = result.value.person
  const atlas = await loadAtlasImage()
  const canvas = document.createElement('canvas')
  const ctx = canvas.getContext('2d')
  const greeting = getGreeting(person)
  if (kind === 'red-envelope') {
    canvas.width = 1080; canvas.height = 1440
    const bg = ctx.createLinearGradient(0, 0, 1080, 1440)
    bg.addColorStop(0, '#a8332e'); bg.addColorStop(.55, '#7d2528'); bg.addColorStop(1, '#381f26')
    ctx.fillStyle = bg; ctx.fillRect(0, 0, 1080, 1440)
    ctx.fillStyle = 'rgba(235,195,120,.09)'
    for (let i = 0; i < 18; i++) { ctx.beginPath(); ctx.arc((i % 6) * 220 + 20, Math.floor(i / 6) * 260 + 60, 88, 0, Math.PI * 2); ctx.fill() }
    drawGiftFrame(ctx, 1080, 1440, '#e8cc8c', 28)
    ctx.textAlign = 'center'; ctx.fillStyle = '#f5dda9'; ctx.font = '32px serif'
    ctx.fillText('江 湖 知 己  ·  江 湖 贺 礼', 540, 105)
    ctx.fillStyle = '#f2d9a7'; ctx.beginPath(); ctx.arc(540, 520, 295, 0, Math.PI * 2); ctx.fill()
    drawPortrait(ctx, atlas, person, 255, 235, 570, 570)
    const shade = ctx.createLinearGradient(0, 720, 0, 1010)
    shade.addColorStop(0, 'rgba(44,26,26,0)'); shade.addColorStop(1, 'rgba(54,23,27,.94)')
    ctx.fillStyle = shade; ctx.fillRect(100, 700, 880, 300)
    ctx.fillStyle = '#fff0cf'; ctx.font = 'bold 76px serif'; ctx.fillText(person.name, 540, 910, 900)
    ctx.fillStyle = '#f1d8a4'; ctx.font = '38px serif'; ctx.fillText(person.archetype, 540, 972, 900)
    ctx.fillStyle = '#fff3dc'; ctx.font = '42px serif'; drawWrapped(ctx, greeting, 540, 1100, 900, 62, 2)
    ctx.fillStyle = '#dfbb7d'; ctx.font = '24px serif'; ctx.fillText('心意随红包一起送达', 540, 1320)
  } else if (kind === 'phone-wallpaper') {
    canvas.width = 1440; canvas.height = 2560
    const bg = ctx.createLinearGradient(0, 0, 0, 2560)
    bg.addColorStop(0, '#192d2c'); bg.addColorStop(.48, '#536356'); bg.addColorStop(1, '#172823')
    ctx.fillStyle = bg; ctx.fillRect(0, 0, 1440, 2560)
    ctx.fillStyle = 'rgba(232,199,140,.88)'; ctx.beginPath(); ctx.arc(1100, 420, 178, 0, Math.PI * 2); ctx.fill()
    ctx.strokeStyle = 'rgba(232,199,140,.22)'; ctx.lineWidth = 2
    for (const radius of [310, 440, 570]) { ctx.beginPath(); ctx.arc(1100, 420, radius, 0, Math.PI * 2); ctx.stroke() }
    drawMountainLine(ctx, -60, 980, 1560, 720, '#748276', 25)
    drawMountainLine(ctx, -40, 1260, 1520, 600, '#394c43', -12)
    drawMountainLine(ctx, 0, 1500, 1440, 520, '#1c3029', 0)
    drawGiftFrame(ctx, 1440, 2560, 'rgba(235,208,159,.7)', 46)
    ctx.textAlign = 'center'; ctx.fillStyle = '#f2d8a7'; ctx.font = '32px serif'; ctx.fillText('江 湖 知 己', 720, 185)
    ctx.fillStyle = '#fff0cf'; ctx.font = 'bold 68px serif'; ctx.fillText(person.archetype, 720, 340, 1180)
    ctx.save(); ctx.beginPath(); ctx.arc(720, 1200, 480, 0, Math.PI * 2); ctx.clip(); drawPortrait(ctx, atlas, person, 240, 720, 960, 960); ctx.restore()
    ctx.textAlign = 'center'; ctx.fillStyle = '#fff4dd'; ctx.font = 'bold 100px serif'; ctx.fillText(person.name, 720, 1880, 1200)
    ctx.fillStyle = '#f1d7a5'; ctx.font = '42px serif'; drawWrapped(ctx, person.verdict, 720, 1990, 1130, 64, 3)
    ctx.fillStyle = '#e7c98f'; ctx.font = '30px serif'; ctx.fillText('愿你自在江湖，常有知己相伴', 720, 2310, 1180)
  } else {
    canvas.width = 2560; canvas.height = 1440
    const bg = ctx.createLinearGradient(0, 0, 2560, 1440)
    bg.addColorStop(0, '#1b302d'); bg.addColorStop(.52, '#526459'); bg.addColorStop(1, '#20342e')
    ctx.fillStyle = bg; ctx.fillRect(0, 0, 2560, 1440)
    ctx.fillStyle = 'rgba(232,199,140,.82)'; ctx.beginPath(); ctx.arc(2030, 330, 165, 0, Math.PI * 2); ctx.fill()
    drawMountainLine(ctx, 930, 430, 1730, 650, '#778678', 25)
    drawMountainLine(ctx, 900, 720, 1770, 570, '#3c5046', -15)
    drawMountainLine(ctx, 930, 940, 1720, 500, '#1b2c26', 0)
    drawGiftFrame(ctx, 2560, 1440, 'rgba(235,208,159,.72)', 44)
    ctx.textAlign = 'left'; ctx.fillStyle = '#f2d8a7'; ctx.font = '34px serif'; ctx.fillText('江 湖 知 己  ·  你 的 江 湖 人 格', 170, 220)
    ctx.fillStyle = '#fff0cf'; ctx.font = 'bold 106px serif'; ctx.fillText(person.archetype, 170, 420, 1120)
    ctx.fillStyle = '#fff7e8'; ctx.font = 'bold 150px serif'; ctx.fillText(person.name, 170, 620, 1120)
    ctx.fillStyle = '#e8c98e'; ctx.font = '48px serif'; drawWrapped(ctx, greeting, 170, 760, 1080, 72, 2)
    ctx.fillStyle = '#f2ead7'; ctx.font = '34px serif'; drawWrapped(ctx, person.verdict, 170, 950, 1080, 58, 3)
    ctx.save(); ctx.beginPath(); ctx.arc(1960, 760, 520, 0, Math.PI * 2); ctx.clip(); drawPortrait(ctx, atlas, person, 1440, 240, 1040, 1040); ctx.restore()
    ctx.strokeStyle = 'rgba(235,208,159,.8)'; ctx.lineWidth = 5; ctx.beginPath(); ctx.arc(1960, 760, 532, 0, Math.PI * 2); ctx.stroke()
  }
  const blob = await new Promise(resolve => canvas.toBlob(resolve, 'image/png'))
  if (!blob) throw new Error('赠礼图片生成失败，请重试。')
  return blob
}
async function generateGift(kind) {
  if (!result.value || giftBusy.value) return
  giftError.value = ''; giftBusy.value = kind
  try {
    const blob = await createGiftBlob(kind)
    const previous = giftImages.value[kind]
    if (previous?.url) URL.revokeObjectURL(previous.url)
    const suffix = kind === 'red-envelope' ? 'hongbao' : kind === 'phone-wallpaper' ? 'phone-wallpaper' : 'desktop-wallpaper'
    giftImages.value = { ...giftImages.value, [kind]: { blob, url: URL.createObjectURL(blob), filename: `jianghu-${result.value.person.id}-${suffix}.png` } }
  } catch (error) {
    giftError.value = error.message || '图片生成失败，请重试。'
  } finally { giftBusy.value = '' }
}
function downloadGift(kind) {
  const gift = giftImages.value[kind]
  if (gift) saveShareImage(gift.blob, gift.filename)
}
function clearGiftImages() {
  Object.values(giftImages.value).forEach(gift => gift.url && URL.revokeObjectURL(gift.url))
  giftImages.value = {}; giftError.value = ''
}
async function createShareFile(outcome) {
  const p = outcome.person
  const image = new Image()
  image.src = portraitAtlas
  await image.decode()
  const canvas = document.createElement('canvas')
  // Export at 2x so text and borders stay crisp on modern phones and print previews.
  canvas.width = 2160
  canvas.height = 2700
  const ctx = canvas.getContext('2d')
  ctx.scale(2, 2)
  const cellWidth = image.naturalWidth / 4
  const cellHeight = image.naturalHeight / 6
  const col = p.atlasIndex % 4
  const row = Math.floor(p.atlasIndex / 4)
  // The source portraits are square; crop to the 4:5 card ratio instead of stretching them.
  const cropWidth = cellHeight * 0.8
  const cropX = col * cellWidth + (cellWidth - cropWidth) / 2
  ctx.imageSmoothingEnabled = true
  ctx.imageSmoothingQuality = 'high'
  ctx.drawImage(image, cropX, row * cellHeight, cropWidth, cellHeight, 0, 0, 1080, 1350)
  const shade = ctx.createLinearGradient(0, 390, 0, 1350)
  shade.addColorStop(0, 'rgba(14, 22, 20, 0.05)')
  shade.addColorStop(0.33, 'rgba(14, 22, 20, 0.62)')
  shade.addColorStop(1, 'rgba(14, 22, 20, 0.96)')
  ctx.fillStyle = shade
  ctx.fillRect(0, 0, canvas.width, canvas.height)
  ctx.strokeStyle = 'rgba(231, 197, 139, 0.9)'
  ctx.lineWidth = 3
  ctx.strokeRect(26, 26, 1028, 1298)
  ctx.textAlign = 'center'
  ctx.fillStyle = '#f2d8a7'
  ctx.font = '24px serif'
  ctx.fillText('江 湖 知 己  ·  人 物 性 格 测 试', 540, 90)
  ctx.fillStyle = '#fff4de'
  ctx.font = 'bold 74px serif'
  ctx.fillText(`你有${p.archetype}的灵魂`, 540, 790, 960)
  ctx.fillStyle = '#f2d8a7'
  ctx.font = '32px serif'
  ctx.fillText(`${p.novel}  ·  ${p.epithet}`, 540, 850, 960)
  ctx.fillStyle = '#fff8eb'
  ctx.font = 'bold 104px serif'
  ctx.fillText(p.name, 540, 990)
  ctx.fillStyle = '#f3dfbf'
  ctx.font = '34px serif'
  ctx.fillText(`「${p.share}」`, 540, 1058, 930)
  ctx.fillStyle = '#fff5e6'
  ctx.font = '30px serif'
  ctx.fillText(`你的光芒：${p.strengths[0]}`, 540, 1140, 940)
  ctx.fillStyle = '#ead6b6'
  ctx.font = '27px serif'
  ctx.fillText(p.verdict, 540, 1205, 940)
  ctx.fillStyle = '#f2d8a7'
  ctx.font = '24px serif'
  ctx.fillText(`你也有一点 ${outcome.runnerUp.name} 的气质`, 540, 1250, 940)
  ctx.fillText(`与你的选择相似度 ${outcome.similarity}%  ·  测测你的江湖知己`, 540, 1295, 960)
  const blob = await new Promise(resolve => canvas.toBlob(resolve, 'image/png'))
  if (!blob) throw new Error('分享卡生成失败')
  return new File([blob], `jianghu-${p.id}.png`, { type: 'image/png' })
}
function calculate() {
  const raw = Object.fromEntries(dimensions.map(d => [d, 0]))
  const capacity = Object.fromEntries(dimensions.map(d => [d, 0]))
  activeQuestions.value.forEach((q, qi) => {
    dimensions.forEach((d, di) => { capacity[d] += Math.max(...q.options.map(option => Math.abs(option[1][di]))) })
    const picked = q.options[answers.value[qi]][1]
    dimensions.forEach((d, di) => { raw[d] += picked[di] })
  })
  const scores = Object.fromEntries(dimensions.map(d => [d, Math.round(50 + 50 * raw[d] / Math.max(capacity[d], 1))]))
  const ranked = people.map(person => ({ person, distance: Math.sqrt(dimensions.reduce((sum, d) => sum + ((scores[d] - person.traits[d]) / 100) ** 2, 0)) })).sort((a,b) => a.distance - b.distance || a.person.id.localeCompare(b.person.id))
  return { person: ranked[0].person, runnerUp: ranked[1].person, scores, similarity: Math.round((1 - ranked[0].distance / Math.sqrt(dimensions.length)) * 100), runnerUpSimilarity: Math.round((1 - ranked[1].distance / Math.sqrt(dimensions.length)) * 100), closeness: ranked[1].distance - ranked[0].distance }
}
async function finish() {
  if (answers.value.length !== questionCount || answers.value.some(v => v === undefined)) return
  loading.value = true
  const match = calculate()
  result.value = { ...match, date: new Date().toISOString() }
  clearGiftImages()
  localStorage.setItem('jianghu-result', JSON.stringify(result.value))
  stage.value = 'result'
  shareFile.value = null
  createShareFile(result.value).then(file => { shareFile.value = file }).catch(error => console.error('分享卡生成失败：', error))
  if (supabase && consent.value) {
    const { error } = await supabase.from('quiz_results').insert({ quiz_slug: 'jianghu-character', result_person_id: match.person.id, dimension_scores: match.scores })
    if (error) console.warn('结果已保存在本机，在线保存未成功：', error.message)
  }
  loading.value = false
}
async function share() {
  const p = result.value.person
  const text = `我最像武侠世界里的「${p.name}」——${p.epithet}。${p.share}\n来测测你的江湖知己：${location.href}`
  const file = shareFile.value
  if (!file) return
  try {
    if (navigator.canShare?.({ files: [file] })) {
      await navigator.share({ title: `我是${p.name}型`, text, files: [file] })
    } else if (navigator.share) {
      saveShareImage(file, file.name)
      await navigator.share({ title: `我是${p.name}型`, text })
    } else {
      saveShareImage(file, file.name)
      try { await navigator.clipboard?.writeText(text) } catch {}
      copied.value = true
      setTimeout(() => copied.value = false, 2200)
    }
    if (navigator.canShare?.({ files: [file] }) || navigator.share) {
      copied.value = true
      setTimeout(() => copied.value = false, 2200)
    }
  } catch (error) {
    if (error?.name !== 'AbortError') console.error('分享卡生成失败：', error)
  }
}
function restart() { start(); window.scrollTo({ top: 0, behavior: 'smooth' }) }
</script>

<template>
  <main class="shell" :data-theme="activeTheme">
    <header class="topbar">
      <a class="brand" href="#" @click.prevent="stage='home'"><span class="brand-mark"><Compass :size="19" /></span><span>江湖知己</span></a>
      <div class="top-actions"><div class="top-meta"><span class="live-dot"></span> 一场关于你的江湖小测</div><button class="theme-toggle" :aria-label="`当前${themeLabel}，点击切换`" :title="`${themeLabel} · 点击切换`" @click="cycleTheme"><Sun v-if="activeTheme==='dark'" :size="17" /><Moon v-else :size="17" /><span>{{ themeLabel }}</span></button></div>
    </header>

    <section v-if="stage==='home'" class="hero page-enter">
      <div class="hero-copy">
        <div class="eyebrow"><span class="eyebrow-line"></span> 人物性格趣味测试 <span class="eyebrow-line"></span></div>
        <h1>你最像哪位<br /><em>武侠人物？</em></h1>
        <p class="hero-desc">十五道情境题，照见你的江湖底色。<br />去遇见那个与你心意相通的人。</p>
        <div class="hero-cta"><button class="primary-btn" @click="start">开始入江湖 <ArrowRight :size="18" /></button><span class="duration"><span class="duration-dot"></span>约 3 分钟 · 每次随机 15 题</span></div>
        <label class="hero-footnote consent-label"><input v-model="consent" type="checkbox" /><Shield :size="15" /> 同意匿名提交匹配结果与维度分数，帮助改进测试（可选）</label>
      </div>
      <div class="art-wrap" aria-label="月下山门前，一位佩剑侠客独行入江湖">
        <div class="moon-gate"><i></i><b></b><span></span></div>
        <div class="bamboo bamboo-left"><i></i><i></i><i></i><b></b><b></b></div>
        <div class="bamboo bamboo-right"><i></i><i></i><i></i><b></b><b></b></div>
        <div class="sun"></div><div class="ring ring-one"></div><div class="ring ring-two"></div>
        <div class="mountain mountain-back"></div><div class="mountain mountain-mid"></div><div class="mountain mountain-front"></div>
        <div class="stone-path"></div>
        <div class="figure"><div class="topknot"></div><div class="head"></div><div class="neck"></div><div class="body"></div><div class="sleeve sleeve-left"></div><div class="sleeve sleeve-right"></div><div class="belt"></div><div class="robe"></div><div class="cape"></div><div class="scabbard"></div><div class="sword"></div></div>
        <div class="art-caption"><span>江湖 · 人心</span><i></i><span>一念之间</span></div>
        <span class="art-vertical">问心 · 见性 · 识人</span>
      </div>
      <div class="intro-strip"><div><Sparkles :size="17" /><span>原创情境题</span></div><i></i><div><Feather :size="17" /><span>22 位武侠人物</span></div><i></i><div><Heart :size="17" /><span>判词与专属解读</span></div></div>
    </section>

    <section v-else-if="stage==='quiz'" class="quiz-layout page-enter">
      <aside class="quiz-aside"><div class="aside-kicker">江湖问心</div><h2>每一次选择，<br /><em>都是你的答案。</em></h2><p>没有对错，只看你如何应对。</p><div class="aside-scene" aria-hidden="true"><div class="aside-lantern"></div><div class="aside-scroll"><i></i><i></i><i></i></div><div class="aside-brush"></div><span>侠</span></div><div class="aside-numeral">{{ String(current+1).padStart(2,'0') }} <span>/ {{ String(questionCount).padStart(2,'0') }}</span></div></aside>
      <div class="question-panel">
        <div class="quiz-topline"><button class="back-link" @click="back"><ArrowLeft :size="16" /> {{ current===0 ? '返回首页' : '上一题' }}</button><span>{{ String(current+1).padStart(2,'0') }} <b>/</b> {{ String(questionCount).padStart(2,'0') }}</span></div>
        <div class="progress-track"><div class="progress-fill" :style="{width: `${(current+1)/questionCount*100}%`}"></div></div>
        <div class="question-tags"><span v-for="tag in activeQuestions[current].tags" :key="tag">{{ tag }}</span></div>
        <p class="scene-copy">{{ activeQuestions[current].scene }}</p>
        <h1 class="question-title">{{ activeQuestions[current].prompt }}</h1>
        <div class="options-list">
          <button v-for="(option,index) in activeQuestions[current].options" :key="index" class="option-card" :class="{chosen:selected===index}" @click="choose(index)">
            <span class="option-letter">{{ ['A','B','C','D'][index] }}</span><span class="option-text">{{ option[0] }}</span><span class="option-check"><Check :size="16" /></span>
          </button>
        </div>
        <div class="question-actions"><span class="answer-hint">{{ selected===undefined ? '选择一个最接近你本能的答案' : '已记录你的选择' }}</span><button class="next-btn" :disabled="selected===undefined || loading" @click="next">{{ current===questionCount-1 ? (loading?'正在解读…':'揭晓我的人物') : '下一题' }} <ArrowRight :size="17" /></button></div>
      </div>
    </section>

    <section v-else-if="stage==='result' && result" class="result-page page-enter">
      <div class="result-overline"><span></span> 你的江湖知己 · 测试结果 <span></span></div>
      <div class="result-layout">
        <div class="result-art" :style="{'--person-color':result.person.palette}">
          <div class="result-portrait" :style="{backgroundImage:`url(${portraitAtlas})`, backgroundPosition:`${(result.person.atlasIndex % 4) * 33.333}% ${Math.floor(result.person.atlasIndex / 4) * 20}%`}" role="img" :aria-label="`${result.person.name}人物插画`"></div>
          <div class="result-art-shade"></div>
          <div class="result-art-label"><span>{{ result.person.archetype }}</span><b>{{ result.person.name }}</b><small>{{ result.person.novel }}</small></div>
          <div class="seal-mark">知己</div><div class="art-poem">{{ result.person.verdict }}</div>
        </div>
        <div class="result-copy">
          <div class="result-match">你的江湖人格 · {{ result.person.epithet }}</div>
          <h1>{{ result.person.name }}<span>型</span></h1>
          <p class="result-line">“{{ result.person.share }}”</p>
          <p class="result-profile">{{ result.person.profile }}</p>
          <div class="match-chip"><Sparkles :size="15" /><span>与你的选择相似度</span><b>{{ result.similarity }}%</b></div>
          <div class="result-share-nudge">把这份江湖判词，送给那个最懂你的人。</div>
          <div class="result-actions"><button class="primary-btn" :disabled="!shareFile" @click="share"><Share2 :size="17" />{{ !shareFile?'正在绘制你的分享卡…':copied?'分享卡已生成':'生成我的分享卡' }}</button><button class="restart-btn" @click="restart"><RotateCcw :size="16" /> 再测一次</button></div>
        </div>
      </div>
      <div class="verdict-strip"><span class="verdict-mark">判</span><div><small>你的江湖判词</small><p>“{{ result.person.verdict }}”</p></div><Sparkles :size="19" /></div>
      <div class="insight-grid">
        <article class="insight-card why-card"><div class="insight-heading"><span class="insight-icon"><Sparkles :size="17" /></span><h3>为什么是 {{ result.person.name }}？</h3></div><p>{{ result.person.why }}</p><div class="close-person">你也有一点 <b>{{ result.runnerUp.name }}</b> 的{{ result.runnerUp.archetype }}气质 <ChevronRight :size="14" /></div></article>
        <article class="insight-card"><div class="insight-heading"><span class="insight-icon"><Shield :size="17" /></span><h3>你的闪光之处</h3></div><ul><li v-for="item in result.person.strengths" :key="item">{{ item }}</li></ul></article>
        <article class="insight-card"><div class="insight-heading"><span class="insight-icon"><Feather :size="17" /></span><h3>值得留意的另一面</h3></div><ul><li v-for="item in result.person.edges" :key="item">{{ item }}</li></ul></article>
      </div>
      <section class="gift-download-section" aria-labelledby="gift-download-title">
        <div class="gift-section-heading"><div><span>江湖赠礼</span><h2 id="gift-download-title">把你的江湖知己带在身边</h2><p>按本次匹配结果生成，贺词也为你挑好了。</p></div><span class="gift-seal">可下载</span></div>
        <div class="gift-download-grid">
          <article v-for="gift in giftOptions" :key="gift.id" class="gift-download-card">
            <div class="gift-card-top"><span class="gift-number">{{ String(giftOptions.indexOf(gift)+1).padStart(2,'0') }}</span><h3>{{ gift.title }}</h3></div>
            <p>{{ gift.description }}</p>
            <div v-if="giftImages[gift.id]" class="gift-preview-frame"><img :src="giftImages[gift.id].url" :alt="`${result.person.name}的${gift.title}预览`" /></div>
            <div v-else class="gift-preview-placeholder" :class="`gift-placeholder-${gift.id}`"><span>{{ result.person.name }}</span><b>{{ gift.id==='red-envelope' ? '江湖贺礼' : gift.id==='phone-wallpaper' ? '手机壁纸' : '桌面壁纸' }}</b><small>{{ getGreeting(result.person) }}</small></div>
            <div class="gift-buttons">
              <button class="gift-generate-btn" :disabled="Boolean(giftBusy)" @click="generateGift(gift.id)">{{ giftBusy===gift.id ? '正在绘制…' : giftImages[gift.id] ? '重新生成' : '生成预览' }}</button>
              <button class="gift-download-btn" :disabled="!giftImages[gift.id]" @click="downloadGift(gift.id)">下载 PNG <ArrowRight :size="15" /></button>
            </div>
            <small v-if="gift.id==='red-envelope'" class="gift-card-note">保存后可在微信红包页尝试制作自定义封面</small>
          </article>
        </div>
        <p v-if="giftError" class="gift-error" role="alert">{{ giftError }}</p>
        <p class="gift-local-note">图片在你的浏览器本地生成，不会上传答题内容。手机壁纸 1440 × 2560 · 电脑壁纸 2560 × 1440</p>
      </section>
      <div class="result-disclaimer">这是依据本次选择生成的娱乐向角色匹配，仅供自我观察与分享。{{ consent ? '你已选择匿名提交匹配结果。' : '你的答案仅保存在本机。' }}</div>
    </section>

    <footer class="footer"><span>江湖知己 <i>·</i> 人物性格趣味测试</span><span>仅依据当次作答生成娱乐向结果</span></footer>
  </main>
</template>
