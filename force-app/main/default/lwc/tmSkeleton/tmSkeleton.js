import { LightningElement, api } from 'lwc';

export default class TmSkeleton extends LightningElement {
    @api count = 3;

    get rows() {
        const n = parseInt(this.count, 10) || 3;
        return Array.from({ length: n }, (_, i) => ({ key: `sk-${i}` }));
    }
}
