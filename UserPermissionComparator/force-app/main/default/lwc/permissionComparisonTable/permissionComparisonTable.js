import { LightningElement, api, track } from 'lwc';

const PAGE_SIZE = 50;

export default class PermissionComparisonTable extends LightningElement {
    @api category;
    @api userAName = 'Source User';
    @api userBName = 'Target User';
    
    @track filterText = '';
    @track pendingFilterText = '';
    @track statusFilter = 'all';
    @track currentPage = 1;
    @track isApplyingFilter = false;
    
    // REAL FIX: Accept filter from parent as reactive property
    _initialFilter = 'all';
    @api
    get initialFilter() {
        return this._initialFilter;
    }
    set initialFilter(value) {
        this._initialFilter = value;
        if (value) {
            this.applyFilterFromProp(value);
        }
    }
    
    // PERFORMANCE FIX: Cache for filtered and displayed items
    _items = [];
    _filteredItemsCache = null;
    _displayedItemsCache = null;
    _cacheKey = '';
    
    @api
    get items() {
        return this._items;
    }
    set items(value) {
        this._items = value || [];
        this.invalidateCache();
    }
    
    // PERFORMANCE: Invalidate cache when filters change
    invalidateCache() {
        this._filteredItemsCache = null;
        this._displayedItemsCache = null;
        this._cacheKey = `${this.statusFilter}_${this.filterText}_${this._items.length}`;
    }
    
    // PERFORMANCE FIX: Cached getters with memoization
    get filteredItems() {
        const cacheKey = `${this.statusFilter}_${this.filterText}_${this._items.length}`;
        
        // Return cached result if nothing changed
        if (this._cacheKey === cacheKey && this._filteredItemsCache) {
            return this._filteredItemsCache;
        }
        
        if (!this._items || this._items.length === 0) {
            this._filteredItemsCache = [];
            return [];
        }
        
        let filtered = this._items;
        
        // Apply status filter (immediate)
        if (this.statusFilter !== 'all') {
            filtered = filtered.filter(item => {
                const status = item.status;
                switch (this.statusFilter) {
                    case 'A-only':
                        return status === 'Source User Only' || status === 'A-only';
                    case 'B-only':
                        return status === 'Target User Only' || status === 'B-only';
                    case 'Different':
                        return status === 'Different';
                    case 'Common':
                        return status === 'Common';
                    default:
                        return true;
                }
            });
        }
        
        // Apply text filter (only when applied via button)
        if (this.filterText && this.filterText.length > 0) {
            const searchLower = this.filterText.toLowerCase();
            filtered = filtered.filter(item => {
                const name = item.name ? item.name.toLowerCase() : '';
                const valueA = item.userAValue ? item.userAValue.toLowerCase() : '';
                const valueB = item.userBValue ? item.userBValue.toLowerCase() : '';
                return name.includes(searchLower) || valueA.includes(searchLower) || valueB.includes(searchLower);
            });
        }
        
        this._filteredItemsCache = filtered;
        this._cacheKey = cacheKey;
        return filtered;
    }
    
    get displayedItems() {
        // PERFORMANCE FIX: Cache displayed items to prevent recomputation
        if (this._displayedItemsCache && this._cacheKey === `${this.statusFilter}_${this.filterText}_${this._items.length}`) {
            return this._displayedItemsCache;
        }
        
        const filtered = this.filteredItems;
        const displayed = filtered.map(item => {
            const valuesMatch = item.userAValue === item.userBValue;
            const statusClass = this.getStatusClass(item.status);
            const valueClass = valuesMatch ? 'value-cell value-match' : 'value-cell value-different';
            
            return {
                ...item,
                status: this.formatStatusDisplay(item.status),
                statusClass: statusClass,
                userAValueClass: valueClass,
                userBValueClass: valueClass
            };
        });
        
        this._displayedItemsCache = displayed;
        return displayed;
    }
    
    formatStatusDisplay(status) {
        // Format status for display
        if (status === 'A-only') return `${this.userAName} Only`;
        if (status === 'B-only') return `${this.userBName} Only`;
        if (status === 'Source User Only') return `${this.userAName} Only`;
        if (status === 'Target User Only') return `${this.userBName} Only`;
        return status; // Common, Different
    }
    
    get paginatedItems() {
        const start = (this.currentPage - 1) * PAGE_SIZE;
        const end = start + PAGE_SIZE;
        return this.displayedItems.slice(start, end);
    }
    
    get totalPages() {
        return Math.ceil(this.displayedItems.length / PAGE_SIZE);
    }
    
    get showPagination() {
        return this.displayedItems.length > PAGE_SIZE;
    }
    
    get isFirstPage() {
        return this.currentPage === 1;
    }
    
    get isLastPage() {
        return this.currentPage >= this.totalPages;
    }
    
    get hasItems() {
        return this.displayedItems.length > 0;
    }
    
    get isFiltered() {
        return this.statusFilter !== 'all' || (this.filterText && this.filterText.length > 0);
    }
    
    get hasSearchChanged() {
        return this.pendingFilterText !== this.filterText;
    }
    
    // Button labels
    get userAOnlyLabel() {
        return `${this.userAName} Only`;
    }
    
    get userBOnlyLabel() {
        return `${this.userBName} Only`;
    }
    
    // Button variants (highlight active filter)
    get showAllVariant() {
        return this.statusFilter === 'all' ? 'brand' : 'neutral';
    }
    
    get showUserAOnlyVariant() {
        return this.statusFilter === 'A-only' ? 'brand' : 'neutral';
    }
    
    get showUserBOnlyVariant() {
        return this.statusFilter === 'B-only' ? 'brand' : 'neutral';
    }
    
    get showDifferentVariant() {
        return this.statusFilter === 'Different' ? 'brand' : 'neutral';
    }
    
    get showCommonVariant() {
        return this.statusFilter === 'Common' ? 'brand' : 'neutral';
    }
    
    // Event handlers
    handleFilterChange(event) {
        this.pendingFilterText = event.target.value;
    }
    
    // PERFORMANCE FIX: Remove unnecessary delay
    handleApplySearch() {
        if (this.filterText !== this.pendingFilterText) {
            this.filterText = this.pendingFilterText;
            this.currentPage = 1;
            this.invalidateCache();
        }
    }
    
    handleClearSearch() {
        this.pendingFilterText = '';
        if (this.filterText !== '') {
            this.filterText = '';
            this.currentPage = 1;
            this.invalidateCache();
        }
    }
    
    // PERFORMANCE FIX: Debounced filter updates
    handleShowAll() {
        if (this.statusFilter !== 'all') {
            this.statusFilter = 'all';
            this.currentPage = 1;
            this.invalidateCache();
        }
    }
    
    handleShowUserAOnly() {
        if (this.statusFilter !== 'A-only') {
            this.statusFilter = 'A-only';
            this.currentPage = 1;
            this.invalidateCache();
        }
    }
    
    handleShowUserBOnly() {
        if (this.statusFilter !== 'B-only') {
            this.statusFilter = 'B-only';
            this.currentPage = 1;
            this.invalidateCache();
        }
    }
    
    handleShowDifferent() {
        if (this.statusFilter !== 'Different') {
            this.statusFilter = 'Different';
            this.currentPage = 1;
            this.invalidateCache();
        }
    }
    
    handleShowCommon() {
        if (this.statusFilter !== 'Common') {
            this.statusFilter = 'Common';
            this.currentPage = 1;
            this.invalidateCache();
        }
    }
    
    handlePreviousPage() {
        if (this.currentPage > 1) {
            this.currentPage--;
        }
    }
    
    handleNextPage() {
        if (this.currentPage < this.totalPages) {
            this.currentPage++;
        }
    }
    
    // Helper methods
    getStatusClass(status) {
        switch(status) {
            case 'A-only':
            case 'Source User Only':
                return 'status-a-only';
            case 'B-only':
            case 'Target User Only':
                return 'status-b-only';
            case 'Common':
                return 'status-common';
            case 'Different':
                return 'status-different';
            default:
                return '';
        }
    }
    
    // REAL FIX: Apply filter from parent prop change
    applyFilterFromProp(filterType) {
        const filterMap = {
            'Source User Only': 'A-only',
            'Target User Only': 'B-only',
            'Common': 'Common',
            'Different': 'Different',
            'All': 'all',
            'all': 'all'
        };
        
        const newFilter = filterMap[filterType] || 'all';
        
        // Always apply and invalidate cache
        this.statusFilter = newFilter;
        this.currentPage = 1;
        this.invalidateCache();
        
        // Force recalculation
        const filtered = this.filteredItems;
        console.log(`[${this.category}] Applied filter: ${filterType} -> ${newFilter}, filtered items: ${filtered.length}`);
    }
    
    // Legacy API method - kept for compatibility but may not be needed
    @api
    applyFilter(filterType) {
        this.applyFilterFromProp(filterType);
    }
}