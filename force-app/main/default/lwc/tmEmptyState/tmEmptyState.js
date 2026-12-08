import { LightningElement, api } from 'lwc';

export default class TmEmptyState extends LightningElement {
    @api title = 'Nothing here yet';
    @api message = 'Check back later for updates.';
}
