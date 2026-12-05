import { mount } from 'svelte';
import './app.css';
import App from './App.svelte';
import { startTheme } from './lib/theme';

mount(App, { target: document.getElementById('app')! });
startTheme().catch((err) => console.error('theme', err));
