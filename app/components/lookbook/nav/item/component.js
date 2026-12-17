import { observeSize } from "@helpers/layout";

export default function navItemComponent({ id, matchers }) {
  let revealObserver;
  matchers = matchers.map((matcher) =>
    matcher.replace(/\s/g, "").toLowerCase()
  );

  return {
    filteredOut: false,

    active: false,

    get open() {
      return this.isCollection && this.isOpen(id);
    },

    get children() {
      return this.$refs.items ? Array.from(this.$refs.items.children) : [];
    },

    get isCollection() {
      return !this.$refs.link;
    },

    destroy() {
      revealObserver?.disconnect();
    },

    checkActive() {
      revealObserver?.disconnect();
      this.active =
        this.$refs.link &&
        window.location.pathname === this.$refs.link.getAttribute("href");

      if (this.active) {
        const link = this.$refs.link;
        const block = link.getClientRects().length ? "nearest" : "center";
        this.$dispatch("nav:reveal");
        // Closed folders can take another frame to reveal their children.
        revealObserver = observeSize(link, ({ height }) => {
          if (!height) return;
          revealObserver.disconnect();
          link.scrollIntoView({ block });
        });
      }
    },

    toggle() {
      this.toggleOpen(id);
    },

    async filter(text) {
      if (this.isCollection) {
        this.filteredOut = true;
        this.children.forEach(async (child) => {
          const data = Alpine.$data(child);
          await data.filter(text);
          if (!data.filteredOut) {
            this.filteredOut = false;
          }
        });
      } else {
        this.filteredOut = !this.match(text);
      }
      return this;
    },

    match(text) {
      if (text.length) {
        const matched = (matchers || []).map((m) => m.includes(text));
        return matched.filter((m) => m).length;
      }
      return true;
    },

    bindings: {
      toggle: {
        ["x-on:click.stop"]: "toggle",
        ["x-ref"]: "toggle",
      },
      link: {
        [":class"]: "{'!bg-lookbook-nav-item-active':active}",
        ["x-ref"]: "link",
      },
    },
  };
}
