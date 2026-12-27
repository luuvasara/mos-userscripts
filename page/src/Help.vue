<!-- An (i) button with a tooltip: opens on hover, keyboard focus or a tap. -->
<template>
  <v-btn icon variant="text" size="x-small" :aria-label="text">
    <v-icon icon="mdi-information-outline" size="18" />
    <v-tooltip activator="parent" :text="text" location="top" max-width="300" open-on-click />
  </v-btn>
</template>

<script setup>
defineProps({ text: { type: String, required: true } });
</script>
