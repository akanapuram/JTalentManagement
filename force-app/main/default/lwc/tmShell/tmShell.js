import { LightningElement, api } from 'lwc';
import { loadStyle } from 'lightning/platformResourceLoader';
import tmPortalStyles from '@salesforce/resourceUrl/tmPortalStyles';

export default class TmShell extends LightningElement {
    @api theme = 'careers';
    @api brandLabel = 'TM Portal';
    @api navItemsJson = '[]';
    @api showAuthHint = false;

    _stylesLoaded = false;

    get rootClass() {
        return `tm-shell tm-theme-${this.theme}`;
    }

    get parsedNavItems() {
        try {
            const items = JSON.parse(this.navItemsJson || '[]');
            return items.map(item => ({
                ...item,
                linkClass: item.current
                    ? 'tm-shell__nav-link tm-shell__nav-link--current'
                    : 'tm-shell__nav-link',
                ariaCurrent: item.current ? 'page' : null
            }));
        } catch (e) {
            return [];
        }
    }

    get currentYear() {
        return new Date().getFullYear();
    }

    connectedCallback() {
        if (!this._stylesLoaded) {
            loadStyle(this, tmPortalStyles)
                .then(() => {
                    this._stylesLoaded = true;
                })
                .catch(err => {
                    console.error('tmShell: failed to load tmPortalStyles', err);
                });
        }
    }
}
