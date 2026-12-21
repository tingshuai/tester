import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'

export default defineConfig({
  plugins: [vue()],
  // The first quiz lives at /jianghu on ohoo.fyi.
  base: '/jianghu/',
})
