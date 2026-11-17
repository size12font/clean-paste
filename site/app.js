import { cleanText } from './clean-text.mjs';

const tabs = [...document.querySelectorAll('[data-sample]')];
const panel = document.querySelector('#demo-panels');
const source = document.querySelector('#source-content');
const result = document.querySelector('#result-content');
const afterPanel = document.querySelector('.after-panel');
const customInput = document.querySelector('.custom-input');
const textarea = document.querySelector('#custom-text');
const characterCount = document.querySelector('#character-count');
const sourceFooter = document.querySelector('.source-footer');
const switchButton = document.querySelector('.clean-switch');
const switchLabel = document.querySelector('#switch-label strong');
const afterLabel = document.querySelector('#after-label');
const resultStatus = document.querySelector('#result-status');
const copyButton = document.querySelector('.copy-button');
const copyLabel = document.querySelector('.copy-label');
const announcement = document.querySelector('#demo-announcement');
const toast = document.querySelector('.toast');
const motionPreference = window.matchMedia('(prefers-reduced-motion: reduce)');
let activeSample = 'ai';
let cleanupEnabled = true;
let copyText = '';
let copyFeedbackTimer;
let toastTimer;
let updateVersion = 0;

function announce(message) {
  announcement.textContent = message;
}

function showToast(message) {
  clearTimeout(toastTimer);
  toast.textContent = message;
  toast.classList.add('is-visible');
  toastTimer = setTimeout(() => toast.classList.remove('is-visible'), 2800);
}

function getSampleMarkup(clean) {
  const sample = document.querySelector(`#sample-${activeSample}`).content.firstElementChild.cloneNode(true);
  if (clean) {
    sample.className = 'clean-example';
    sample.querySelectorAll('span, mark, strong, em, b, i').forEach((element) => element.replaceWith(...element.childNodes));
    sample.querySelectorAll('[class]').forEach((element) => element.removeAttribute('class'));
  }
  return sample;
}

function getSampleText(markup) {
  return [...markup.children].map((block) => {
    if (block.matches('ol, ul')) {
      return [...block.children].map((item, index) => `${block.matches('ol') ? `${index + 1}.` : '-'} ${item.textContent}`).join('\n');
    }
    return block.textContent;
  }).join('\n\n');
}

function render({ animate = true } = {}) {
  updateVersion += 1;
  clearTimeout(copyFeedbackTimer);
  copyLabel.textContent = 'Copy';
  copyButton.setAttribute('aria-label', cleanupEnabled ? 'Copy cleaned text' : 'Copy original text');
  switchButton.setAttribute('aria-checked', String(cleanupEnabled));
  switchLabel.textContent = cleanupEnabled ? 'on' : 'off';
  afterPanel.classList.toggle('is-messy', !cleanupEnabled);
  afterLabel.lastChild.textContent = cleanupEnabled ? ' What you actually wanted' : ' Without CleanPaste';

  if (activeSample === 'custom') {
    const text = textarea.value;
    copyText = cleanupEnabled ? cleanText(text) : text;
    characterCount.textContent = text.length.toLocaleString('en-US');
    const content = document.createElement('div');
    content.className = 'custom-result';
    if (copyText.trim()) {
      content.textContent = copyText;
    } else {
      content.className = 'empty-result';
      const label = document.createElement('p');
      label.textContent = 'Your clean text will appear here.';
      content.append(label);
    }
    result.replaceChildren(content);
    resultStatus.textContent = text.trim()
      ? (cleanupEnabled ? 'Cleaned here. Sent nowhere.' : 'Original text, formatting included.')
      : 'Paste some text to give it a try.';
  } else {
    const content = getSampleMarkup(cleanupEnabled);
    result.replaceChildren(content);
    copyText = getSampleText(content);
    resultStatus.textContent = cleanupEnabled ? 'Your words. All tidied up.' : 'Yep. That formatting came along, too.';
  }
  copyButton.disabled = !copyText.trim();
  result.scrollTop = 0;
  afterPanel.classList.remove('is-changing');
  if (animate && !motionPreference.matches) {
    // Finish the previous animation before replaying a quick, local transition.
    void result.offsetWidth;
    afterPanel.classList.add('is-changing');
  }
}

afterPanel.addEventListener('animationend', () => afterPanel.classList.remove('is-changing'));

function selectSample(tab, { moveFocus = false } = {}) {
  activeSample = tab.dataset.sample;
  tabs.forEach((item) => {
    const selected = item === tab;
    item.setAttribute('aria-selected', String(selected));
    item.tabIndex = selected ? 0 : -1;
  });
  panel.setAttribute('aria-labelledby', tab.id);
  const custom = activeSample === 'custom';
  customInput.hidden = !custom;
  source.hidden = custom;
  sourceFooter.hidden = custom;
  if (!custom) source.replaceChildren(getSampleMarkup(false));
  // Keep both cards the same height when the text editor replaces the sample.
  customInput.classList.toggle('with-footer-space', custom);
  render();
  if (moveFocus) tab.focus();
  announce(custom ? 'Paste text or Markdown into the input. Cleanup happens in this browser.' : `${tab.textContent.trim()} example selected. Cleanup is ${cleanupEnabled ? 'on' : 'off'}.`);
}

tabs.forEach((tab, index) => {
  tab.addEventListener('click', () => selectSample(tab));
  tab.addEventListener('keydown', (event) => {
    let nextIndex;
    if (event.key === 'ArrowRight') nextIndex = (index + 1) % tabs.length;
    else if (event.key === 'ArrowLeft') nextIndex = (index - 1 + tabs.length) % tabs.length;
    else if (event.key === 'Home') nextIndex = 0;
    else if (event.key === 'End') nextIndex = tabs.length - 1;
    else return;
    event.preventDefault();
    selectSample(tabs[nextIndex], { moveFocus: true });
  });
});

switchButton.addEventListener('click', () => {
  cleanupEnabled = !cleanupEnabled;
  render();
  announce(cleanupEnabled ? 'CleanPaste on. Formatting cleaned.' : 'CleanPaste off. Original formatting shown.');
});

textarea.addEventListener('input', () => render({ animate: false }));

copyButton.addEventListener('click', async () => {
  const versionAtClick = updateVersion;
  const textAtClick = copyText;
  if (!textAtClick.trim()) return;
  try {
    if (!navigator.clipboard?.writeText) throw new Error('Clipboard API unavailable');
    await navigator.clipboard.writeText(textAtClick);
    if (versionAtClick === updateVersion) {
      clearTimeout(copyFeedbackTimer);
      copyLabel.textContent = 'Copied!';
      copyFeedbackTimer = setTimeout(() => { copyLabel.textContent = 'Copy'; }, 2200);
    }
    showToast('Copied. Ready for wherever you paste next.');
  } catch {
    // Some browsers block clipboard access. Keep the visible text selectable.
    const selection = window.getSelection();
    const range = document.createRange();
    range.selectNodeContents(result);
    selection.removeAllRanges();
    selection.addRange(range);
    showToast('Text selected. Press Command-C or Control-C to copy.');
  }
});

// Native anchor navigation and details remain usable without JavaScript.
if ('IntersectionObserver' in window) {
  const headerObserver = new IntersectionObserver(([entry]) => {
    document.querySelector('.site-header').classList.toggle('is-scrolled', !entry.isIntersecting);
  });
  headerObserver.observe(document.querySelector('.scroll-sentinel'));

  if (!motionPreference.matches) {
    const revealObserver = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          entry.target.classList.add('is-visible');
          revealObserver.unobserve(entry.target);
        }
      });
    }, { threshold: 0.08, rootMargin: '0px 0px 24px 0px' });
    document.documentElement.classList.add('has-reveals');
    document.querySelectorAll('.reveal').forEach((element) => revealObserver.observe(element));
    motionPreference.addEventListener('change', (event) => {
      if (event.matches) {
        document.documentElement.classList.remove('has-reveals');
        revealObserver.disconnect();
      }
    });
  }
}

render({ animate: false });
