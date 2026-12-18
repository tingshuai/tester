<script setup>
import { computed, ref, onMounted } from 'vue'
import { createClient } from '@supabase/supabase-js'
import { ArrowLeft, ArrowRight, Check, ChevronRight, Compass, Feather, Heart, Moon, RotateCcw, Share2, Shield, Sparkles, Sun } from 'lucide-vue-next'
import { dimensions, people, questions } from './data.js'
import portraitAtlas from './assets/wuxia-character-atlas.webp'

const stage = ref('home')
const current = ref(0)
const answers = ref(JSON.parse(localStorage.getItem('jianghu-answers') || '[]'))
const result = ref(null)
const consent = ref(false)
const copied = ref(false)
const loading = ref(false)
const shareFile = ref(null)
const theme = ref(localStorage.getItem('jianghu-theme') || 'system')
const systemDark = ref(false)
const activeTheme = computed(() => theme.value === 'system' ? (systemDark.value ? 'dark' : 'light') : theme.value)
const themeLabel = computed(() => theme.value === 'system' ? '跟随系统' : theme.value === 'dark' ? '深色模式' : '浅色模式')
const progress = computed(() => Math.round(((current.value + (answers.value[current.value] !== undefined ? 1 : 0)) / questions.length) * 100))
const selected = computed(() => answers.value[current.value])
const sbUrl = import.meta.env.VITE_SUPABASE_URL
const sbKey = import.meta.env.VITE_SUPABASE_ANON_KEY
const supabase = sbUrl && sbKey ? createClient(sbUrl, sbKey) : null

onMounted(() => {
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
function start() { answers.value = []; current.value = 0; result.value = null; stage.value = 'quiz'; localStorage.removeItem('jianghu-answers') }
function choose(index) {
  answers.value[current.value] = index
  localStorage.setItem('jianghu-answers', JSON.stringify(answers.value))
}
function back() { if (current.value > 0) current.value--; else stage.value = 'home' }
function next() { if (selected.value === undefined) return; if (current.value < questions.length - 1) current.value++; else finish() }
function saveShareImage(blob, filename) {
  const objectUrl = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.download = filename
  link.href = objectUrl
  link.click()
  setTimeout(() => URL.revokeObjectURL(objectUrl), 1500)
}
async function createShareFile(outcome) {
  const p = outcome.person
  const image = new Image()
  image.src = portraitAtlas
  await image.decode()
  const canvas = document.createElement('canvas')
  canvas.width = 1080
  canvas.height = 1350
  const ctx = canvas.getContext('2d')
  const cellWidth = image.naturalWidth / 4
  const cellHeight = image.naturalHeight / 6
  const col = p.atlasIndex % 4
  const row = Math.floor(p.atlasIndex / 4)
  ctx.drawImage(image, col * cellWidth, row * cellHeight, cellWidth, cellHeight, 0, 0, canvas.width, canvas.height)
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
  questions.forEach((q, qi) => {
    dimensions.forEach((d, di) => { capacity[d] += Math.max(...q.options.map(option => Math.abs(option[1][di]))) })
    const picked = q.options[answers.value[qi]][1]
    dimensions.forEach((d, di) => { raw[d] += picked[di] })
  })
  const scores = Object.fromEntries(dimensions.map(d => [d, Math.round(50 + 50 * raw[d] / Math.max(capacity[d], 1))]))
  const ranked = people.map(person => ({ person, distance: Math.sqrt(dimensions.reduce((sum, d) => sum + ((scores[d] - person.traits[d]) / 100) ** 2, 0)) })).sort((a,b) => a.distance - b.distance || a.person.id.localeCompare(b.person.id))
  return { person: ranked[0].person, runnerUp: ranked[1].person, scores, similarity: Math.round((1 - ranked[0].distance / Math.sqrt(dimensions.length)) * 100), runnerUpSimilarity: Math.round((1 - ranked[1].distance / Math.sqrt(dimensions.length)) * 100), closeness: ranked[1].distance - ranked[0].distance }
}
async function finish() {
  if (answers.value.length !== questions.length || answers.value.some(v => v === undefined)) return
  loading.value = true
  const match = calculate()
  result.value = { ...match, date: new Date().toISOString() }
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
        <div class="hero-cta"><button class="primary-btn" @click="start">开始入江湖 <ArrowRight :size="18" /></button><span class="duration"><span class="duration-dot"></span>约 3 分钟 · 15 道情境题</span></div>
        <label class="hero-footnote consent-label"><input v-model="consent" type="checkbox" /><Shield :size="15" /> 同意匿名提交匹配结果与维度分数，帮助改进测试（可选）</label>
      </div>
      <div class="art-wrap" aria-label="东方山水与人物剪影装饰">
        <div class="sun"></div><div class="ring ring-one"></div><div class="ring ring-two"></div>
        <div class="mountain mountain-back"></div><div class="mountain mountain-mid"></div><div class="mountain mountain-front"></div>
        <div class="figure"><div class="head"></div><div class="body"></div><div class="cape"></div><div class="sword"></div></div>
        <div class="art-caption"><span>江湖 · 人心</span><i></i><span>一念之间</span></div>
        <span class="art-vertical">问心 · 见性 · 识人</span>
      </div>
      <div class="intro-strip"><div><Sparkles :size="17" /><span>原创情境题</span></div><i></i><div><Feather :size="17" /><span>22 位武侠人物</span></div><i></i><div><Heart :size="17" /><span>判词与专属解读</span></div></div>
    </section>

    <section v-else-if="stage==='quiz'" class="quiz-layout page-enter">
      <aside class="quiz-aside"><div class="aside-kicker">江湖问心</div><h2>每一次选择，<br /><em>都是你的答案。</em></h2><p>没有对错，只看你如何应对。</p><div class="aside-seal">侠</div><div class="aside-numeral">{{ String(current+1).padStart(2,'0') }} <span>/ {{ String(questions.length).padStart(2,'0') }}</span></div></aside>
      <div class="question-panel">
        <div class="quiz-topline"><button class="back-link" @click="back"><ArrowLeft :size="16" /> {{ current===0 ? '返回首页' : '上一题' }}</button><span>{{ String(current+1).padStart(2,'0') }} <b>/</b> {{ String(questions.length).padStart(2,'0') }}</span></div>
        <div class="progress-track"><div class="progress-fill" :style="{width: `${(current+1)/questions.length*100}%`}"></div></div>
        <div class="question-tags"><span v-for="tag in questions[current].tags" :key="tag">{{ tag }}</span></div>
        <p class="scene-copy">{{ questions[current].scene }}</p>
        <h1 class="question-title">{{ questions[current].prompt }}</h1>
        <div class="options-list">
          <button v-for="(option,index) in questions[current].options" :key="index" class="option-card" :class="{chosen:selected===index}" @click="choose(index)">
            <span class="option-letter">{{ ['A','B','C','D'][index] }}</span><span class="option-text">{{ option[0] }}</span><span class="option-check"><Check :size="16" /></span>
          </button>
        </div>
        <div class="question-actions"><span class="answer-hint">{{ selected===undefined ? '选择一个最接近你本能的答案' : '已记录你的选择' }}</span><button class="next-btn" :disabled="selected===undefined || loading" @click="next">{{ current===questions.length-1 ? (loading?'正在解读…':'揭晓我的人物') : '下一题' }} <ArrowRight :size="17" /></button></div>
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
      <div class="result-disclaimer">这是依据本次选择生成的娱乐向角色匹配，仅供自我观察与分享。{{ consent ? '你已选择匿名提交匹配结果。' : '你的答案仅保存在本机。' }}</div>
    </section>

    <footer class="footer"><span>江湖知己 <i>·</i> 人物性格趣味测试</span><span>仅依据当次作答生成娱乐向结果</span></footer>
  </main>
</template>
