/* Optional search and category filter; articles remain visible without JavaScript. */
(() => {
  const grid = document.querySelector('#all-posts');
  const search = document.querySelector('#post-search');
  const category = document.querySelector('#category-filter');
  const filters = document.querySelector('.filter-bar');
  const status = document.querySelector('#filter-status');
  const clear = document.querySelector('#clear-filters');
  const empty = document.querySelector('#empty-state');
  if (!grid || !search || !category || !filters || !status || !clear || !empty) return;
  const cards = [...grid.querySelectorAll('.post-card')];
  const categories = [...new Set(cards.map(card => card.dataset.category))].filter(Boolean).sort();
  categories.forEach(name => { const opt = document.createElement('option'); opt.value = opt.textContent = name; category.appendChild(opt); });
  const update = () => {
    const term = search.value.trim().toLowerCase();
    let shown = 0;
    cards.forEach(card => {
      const matched = (!term || card.textContent.toLowerCase().includes(term)) && (!category.value || card.dataset.category === category.value);
      card.hidden = !matched;
      if (matched) shown += 1;
    });
    status.textContent = `${shown} of ${cards.length} articles`;
    empty.hidden = shown !== 0;
  };
  search.addEventListener('input', update);
  category.addEventListener('change', update);
  clear.addEventListener('click', () => { search.value = ''; category.value = ''; update(); search.focus(); });
  filters.hidden = status.hidden = false;
  update();
})();
