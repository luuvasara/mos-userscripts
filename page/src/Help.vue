<!-- An info button with its explanation. With a mouse it opens on hover, with the
     keyboard when the button gets focus; on a touch screen a tap opens it and it
     stays until something else is touched.
     (A tooltip that follows hover closes again as soon as the finger lifts.)
     A tap outside closes it also where a tapped button gets no focus (WebKit), so
     no blur follows. Tab closes it first: closed by losing focus, Vuetify would
     take focus back. -->
<template>
  <v-btn ref="button" icon variant="text" size="x-small" :aria-label="text" @click="open = true" @focus="byKeyboard" @blur="open = false"
    @keydown.tab="open = false" @keydown.esc="open = false">
    <v-icon icon="mdi-information-outline" size="18" />
    <v-tooltip v-model="open" eager activator="parent" :open-on-hover="hovers" :open-on-focus="false" :open-on-click="false"
      :text="text" :aria-label="text" location="top" max-width="300" />
  </v-btn>
</template>

<script setup>
import { onBeforeUnmount, ref, watch } from 'vue';

defineProps({ text: { type: String, required: true } });
const open = ref(false);
const button = ref(null);
const hovers = window.matchMedia('(hover: hover)').matches;
const byKeyboard = (event) => {
  if (event.target.matches(':focus-visible')) open.value = true;
};
const outside = (event) => {
  if (!button.value.$el.contains(event.target)) open.value = false;
};
const listen = (on) => document[on ? 'addEventListener' : 'removeEventListener']('pointerdown', outside, true);
watch(open, listen);
onBeforeUnmount(() => listen(false));
</script>
