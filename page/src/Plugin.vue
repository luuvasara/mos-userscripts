<template>
  <v-container class="pa-0">
    <v-card class="mb-4">
      <v-card-title class="text-wrap">Scripts from Unraid</v-card-title>
      <v-card-text>
        <p class="mb-3">
          Turns the scripts of Unraid's User Scripts plugin into jobs on MOS's cron page. Looking changes nothing.
          Import adds new jobs and copies their scripts to /boot/optional/scripts/cron. It never changes a job or
          script you already have.
        </p>
        <v-text-field
          v-model="source"
          label="Folder with your User Scripts"
          placeholder="/boot/optional/user.scripts"
          hint="A copy of config/plugins/user.scripts from the Unraid flash drive: it holds scripts/ and schedule.json. Any folder on this server works, ex. /mnt/POOL/appdata/user.scripts."
          persistent-hint
          density="comfortable"
        />
        <p class="mt-3 text-caption">
          If the Unraid server still runs, switch its schedules off before these jobs start, or each job runs on both.
        </p>
      </v-card-text>
      <v-card-actions class="flex-wrap">
        <v-btn :loading="busy" @click="check">Look at the folder</v-btn>
        <v-btn color="primary" :disabled="busy || changed || !toAdd" :loading="busy" @click="apply">
          Import {{ toAdd || '' }}
        </v-btn>
      </v-card-actions>
      <v-card-text class="text-caption pt-0">{{ why }}</v-card-text>
    </v-card>

    <v-alert v-if="error" type="error" variant="tonal" class="mb-4">
      {{ error }}
    </v-alert>
    <v-alert v-if="missing" type="info" variant="tonal" class="mb-4">
      <p class="mb-2">There are no scripts in <code>{{ missing }}</code> yet. To bring yours over:</p>
      <ol class="pl-5">
        <li>Copy the folder config/plugins/user.scripts from the Unraid flash drive to this server, ex. over a share.</li>
        <li>Enter the place you copied it to above. The folder itself must hold the folder scripts.</li>
        <li>Press Look at the folder. That only shows what would be added.</li>
      </ol>
    </v-alert>
    <v-alert v-if="warning" type="warning" variant="tonal" class="mb-4">{{ warning }}</v-alert>
    <v-alert v-if="added" type="success" variant="tonal" class="mb-4">
      Added {{ added }} {{ added === 1 ? 'job' : 'jobs' }}. Open Settings, Cron to check them, run one by hand or
      switch one on.
    </v-alert>

    <v-card v-for="s in scripts" :key="s.name" class="mb-2" variant="outlined">
      <v-card-text class="text-break">
        <div class="d-flex flex-wrap align-center ga-2 mb-1">
          <strong>{{ s.name }}</strong>
          <v-chip size="small" :color="actions[s.action].color">{{ actions[s.action].label }}</v-chip>
          <Help :text="actions[s.action].help" />
          <template v-if="s.action === 'add'">
            <v-chip size="small" :color="s.enabled ? 'success' : 'warning'">{{ s.enabled ? 'on' : 'off' }}</v-chip>
            <Help :text="s.enabled ? 'Runs at its time as soon as it is imported.' : 'Arrives switched off, so it cannot run by surprise. Switch it on at Settings, Cron, after checking it.'" />
          </template>
        </div>
        <div v-if="s.schedule">
          Runs: <code>{{ s.schedule }}</code>
          <Help text="Cron time: minute, hour, day, month, weekday, ex. 30 4 * * 0 is Sundays 04:30. @reboot is when the server starts. A script without a usable time gets @daily and arrives off." />
        </div>
        <div v-if="s.note" class="mt-1">{{ sentence(s.note) }}</div>
        <div v-if="s.needs.length" class="mt-1">Found in the script: {{ s.needs.join(', ') }}</div>
      </v-card-text>
    </v-card>

    <p v-if="scripts.length" class="text-caption mt-3">
      Unraid-only things are found by searching the text for known paths and commands, so read your scripts yourself
      too. Cron jobs keep no output: to keep it, write it to a file on a pool in the script, ex.
      exec &gt;&gt;/mnt/POOL/appdata/backup.log 2&gt;&amp;1. Jobs stay when this plugin is removed.
    </p>
  </v-container>
</template>

<script setup>
import { computed, onMounted, ref } from 'vue';
import { getSettings, run, saveSettings } from './api.js';
import Help from './Help.vue';

const actions = {
  add: { label: 'new', color: 'primary', help: 'Becomes a new job when you press Import.' },
  skip: { label: 'kept as is', color: undefined, help: 'A job or script of this name exists. It is not changed.' },
  refuse: { label: 'not read', color: 'error', help: 'This file is not imported. The reason is below.' },
};
const source = ref('');
const read = ref('');
const scripts = ref([]);
const error = ref('');
const warning = ref('');
const added = ref(0);
const missing = ref('');
const busy = ref(false);

const toAdd = computed(() => scripts.value.filter((s) => s.action === 'add').length);
const changed = computed(() => source.value.trim() !== read.value);
const why = computed(() => {
  if (busy.value) return 'Working.';
  if (changed.value) return 'Import is off: look at the folder first, to see what would be added.';
  if (toAdd.value) return 'Import adds the scripts marked new below.';
  if (scripts.value.length) return 'Import is off: nothing here is new.';
  return 'Import is off: no script has been read.';
});
const sentence = (s) => s.charAt(0).toUpperCase() + s.slice(1) + (s.endsWith('.') ? '' : '.');

async function guard(work) {
  busy.value = true;
  error.value = '';
  try {
    await work();
  } catch (e) {
    error.value = e.message;
  } finally {
    busy.value = false;
  }
}

async function plan() {
  scripts.value = [];
  warning.value = '';
  missing.value = '';
  const out = await run('plan');
  scripts.value = out.scripts;
  warning.value = out.warning;
  missing.value = out.missing ? out.source : '';
}

const check = () =>
  guard(async () => {
    added.value = 0;
    const folder = source.value.trim();
    await saveSettings({ source: folder });
    read.value = folder;
    await plan();
  });

const apply = () =>
  guard(async () => {
    const out = await run('apply');
    const count = out.scripts.filter((s) => s.action === 'add').length;
    await plan();
    added.value = count;
  });

onMounted(() =>
  guard(async () => {
    const settings = await getSettings();
    source.value = read.value = settings.source || '/boot/optional/user.scripts';
    await plan();
  }),
);
</script>

<style scoped>
/* Text in a tinted box or chip: the tint, border and icon carry the colour, the words are read like any other. */
:deep(.v-alert--variant-tonal .v-alert__content), :deep(.v-chip--variant-tonal .v-chip__content) { color: rgb(var(--v-theme-on-surface)); }
</style>
