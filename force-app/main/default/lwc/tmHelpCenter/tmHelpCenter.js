import { LightningElement, api, wire } from 'lwc';
import getArticles from '@salesforce/apex/TM_KnowledgeService.getArticles';

export default class TmHelpCenter extends LightningElement {
    @api categoryFilter = '';

    _articles = [];
    isLoading = true;
    hasError = false;

    get navItemsJson() {
        return JSON.stringify([
            { label: 'Home',       href: '/',      current: false },
            { label: 'Open Roles', href: '/jobs',  current: false },
            { label: 'Help',       href: '/help',  current: true  }
        ]);
    }

    @wire(getArticles, { categoryFilter: '$categoryFilter' })
    wiredArticles({ data, error }) {
        this.isLoading = false;
        if (data) {
            this._articles = data;
            this.hasError = false;
        } else if (error) {
            console.error('tmHelpCenter: getArticles error', error);
            this.hasError = true;
        }
    }

    get articles() {
        return this._articles.map(a => ({
            ...a,
            articleHref: `/help/${a.urlName}`
        }));
    }

    get hasArticles() { return !this.isLoading && !this.hasError && this._articles.length > 0; }
    get showEmpty()   { return !this.isLoading && !this.hasError && this._articles.length === 0; }
}
