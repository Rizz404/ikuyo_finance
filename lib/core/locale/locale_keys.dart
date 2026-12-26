// * Locale keys for easy_localization
// * Usage: LocaleKeys.someKey.tr()
// * Keys map to dot-notation paths in assets/translations/*.json
// * Run `dart run tools/merge_translations.dart` to rebuild assets/translations/
abstract class LocaleKeys {
  // * SharedWidgets — ColorPicker
  static const sharedWidgetsColorPickerCustomColorLabel =
      'sharedWidgets.colorPicker.customColorLabel';

  // * SharedWidgets — DetailActionButtons
  static const sharedWidgetsDetailActionsDelete =
      'sharedWidgets.detailActions.delete';
  static const sharedWidgetsDetailActionsEdit =
      'sharedWidgets.detailActions.edit';

  // * SharedWidgets — Dropdown
  static const sharedWidgetsDropdownSelectOption =
      'sharedWidgets.dropdown.selectOption';

  // * SharedWidgets — FilePicker
  static const sharedWidgetsFilePickerMaxFilesError =
      'sharedWidgets.filePicker.maxFilesError';
  static const sharedWidgetsFilePickerFileSizeError =
      'sharedWidgets.filePicker.fileSizeError';
  static const sharedWidgetsFilePickerFileSizeErrorDesc =
      'sharedWidgets.filePicker.fileSizeErrorDesc';
  static const sharedWidgetsFilePickerPickFailed =
      'sharedWidgets.filePicker.pickFailed';
  static const sharedWidgetsFilePickerChooseFiles =
      'sharedWidgets.filePicker.chooseFiles';
  static const sharedWidgetsFilePickerImagePreviewError =
      'sharedWidgets.filePicker.imagePreviewError';
  static const sharedWidgetsFilePickerVideoPreviewNotImpl =
      'sharedWidgets.filePicker.videoPreviewNotImpl';
  static const sharedWidgetsFilePickerPreviewNotAvailable =
      'sharedWidgets.filePicker.previewNotAvailable';

  // * SharedWidgets — ListBottomSheet
  static const sharedWidgetsListBottomSheetCreateTitle =
      'sharedWidgets.listBottomSheet.createTitle';
  static const sharedWidgetsListBottomSheetCreateSubtitle =
      'sharedWidgets.listBottomSheet.createSubtitle';
  static const sharedWidgetsListBottomSheetSelectManyTitle =
      'sharedWidgets.listBottomSheet.selectManyTitle';
  static const sharedWidgetsListBottomSheetSelectManySubtitle =
      'sharedWidgets.listBottomSheet.selectManySubtitle';
  static const sharedWidgetsListBottomSheetFilterSortTitle =
      'sharedWidgets.listBottomSheet.filterSortTitle';
  static const sharedWidgetsListBottomSheetFilterSortSubtitle =
      'sharedWidgets.listBottomSheet.filterSortSubtitle';
  static const sharedWidgetsListBottomSheetExportTitle =
      'sharedWidgets.listBottomSheet.exportTitle';
  static const sharedWidgetsListBottomSheetExportSubtitle =
      'sharedWidgets.listBottomSheet.exportSubtitle';
  static const sharedWidgetsListBottomSheetOptionsHeader =
      'sharedWidgets.listBottomSheet.optionsHeader';

  // * SharedWidgets — MultiSelectDropdown
  static const sharedWidgetsMultiSelectDropdownSearchHint =
      'sharedWidgets.multiSelectDropdown.searchHint';
  static const sharedWidgetsMultiSelectDropdownNoData =
      'sharedWidgets.multiSelectDropdown.noData';
  static const sharedWidgetsMultiSelectDropdownSelectHint =
      'sharedWidgets.multiSelectDropdown.selectHint';
  static const sharedWidgetsMultiSelectDropdownItemsSelected =
      'sharedWidgets.multiSelectDropdown.itemsSelected';
  static const sharedWidgetsMultiSelectDropdownClearAll =
      'sharedWidgets.multiSelectDropdown.clearAll';
  static const sharedWidgetsMultiSelectDropdownDone =
      'sharedWidgets.multiSelectDropdown.done';

  // * SharedWidgets — BatchDeleteDialog
  static const sharedWidgetsBatchDeleteConfirmTitle =
      'sharedWidgets.batchDelete.confirmTitle';
  static const sharedWidgetsBatchDeleteConfirmMessage =
      'sharedWidgets.batchDelete.confirmMessage';
  static const sharedWidgetsBatchDeleteCancel =
      'sharedWidgets.batchDelete.cancel';
  static const sharedWidgetsBatchDeleteDelete =
      'sharedWidgets.batchDelete.delete';
  static const sharedWidgetsBatchDeleteSelectAll =
      'sharedWidgets.batchDelete.selectAll';
  static const sharedWidgetsBatchDeleteDeselectAll =
      'sharedWidgets.batchDelete.deselectAll';
  static const sharedWidgetsBatchDeleteNoItems =
      'sharedWidgets.batchDelete.noItems';
  static const sharedWidgetsBatchDeleteNoResults =
      'sharedWidgets.batchDelete.noResults';
  static const sharedWidgetsBatchDeleteDeleteButton =
      'sharedWidgets.batchDelete.deleteButton';

  // * SharedWidgets — SearchField
  static const sharedWidgetsSearchFieldNoResultFound =
      'sharedWidgets.searchField.noResultFound';
  static const sharedWidgetsSearchFieldSearchHint =
      'sharedWidgets.searchField.searchHint';
  static const sharedWidgetsSearchFieldClear =
      'sharedWidgets.searchField.clear';

  // * SharedWidgets — SearchableDropdown
  static const sharedWidgetsSearchableDropdownSearchHint =
      'sharedWidgets.searchableDropdown.searchHint';
  static const sharedWidgetsSearchableDropdownNoResults =
      'sharedWidgets.searchableDropdown.noResults';
  static const sharedWidgetsSearchableDropdownSelectOption =
      'sharedWidgets.searchableDropdown.selectOption';
  static const sharedWidgetsSearchableDropdownNoMoreData =
      'sharedWidgets.searchableDropdown.noMoreData';

  // * SharedWidgets — ThemeToggle
  static const sharedWidgetsThemeToggleSwitchToLight =
      'sharedWidgets.themeToggle.switchToLight';
  static const sharedWidgetsThemeToggleSwitchToDark =
      'sharedWidgets.themeToggle.switchToDark';
  static const sharedWidgetsThemeToggleLight =
      'sharedWidgets.themeToggle.light';
  static const sharedWidgetsThemeToggleDark = 'sharedWidgets.themeToggle.dark';
  static const sharedWidgetsThemeToggleSystem =
      'sharedWidgets.themeToggle.system';

  // * SharedWidgets — UserShell
  static const sharedWidgetsUserShellBackToExit =
      'sharedWidgets.userShell.backToExit';
  static const sharedWidgetsUserShellTransactions =
      'sharedWidgets.userShell.transactions';
  static const sharedWidgetsUserShellStatistics =
      'sharedWidgets.userShell.statistics';
  static const sharedWidgetsUserShellAssets = 'sharedWidgets.userShell.assets';
  static const sharedWidgetsUserShellOthers = 'sharedWidgets.userShell.others';

  // ──────────────────────────────────────────────
  // * Asset — Validator
  // ──────────────────────────────────────────────
  static const assetValidatorNameRequired = 'asset.validator.nameRequired';
  static const assetValidatorNameMinLength = 'asset.validator.nameMinLength';
  static const assetValidatorNameMaxLength = 'asset.validator.nameMaxLength';
  static const assetValidatorTypeRequired = 'asset.validator.typeRequired';
  static const assetValidatorBalanceRequired =
      'asset.validator.balanceRequired';
  static const assetValidatorBalanceInvalid = 'asset.validator.balanceInvalid';
  static const assetValidatorBalanceNegative =
      'asset.validator.balanceNegative';
  static const assetValidatorUlidRequired = 'asset.validator.ulidRequired';

  // * Asset — Types
  static const assetTypesCash = 'asset.types.cash';
  static const assetTypesBank = 'asset.types.bank';
  static const assetTypesEWallet = 'asset.types.eWallet';
  static const assetTypesStock = 'asset.types.stock';
  static const assetTypesCrypto = 'asset.types.crypto';

  // * Asset — Filter
  static const assetFilterTitle = 'asset.filter.title';
  static const assetFilterReset = 'asset.filter.reset';
  static const assetFilterTypeLabel = 'asset.filter.typeLabel';
  static const assetFilterTypeAll = 'asset.filter.typeAll';
  static const assetFilterBalanceRange = 'asset.filter.balanceRange';
  static const assetFilterMinLabel = 'asset.filter.minLabel';
  static const assetFilterMaxLabel = 'asset.filter.maxLabel';
  static const assetFilterSortByLabel = 'asset.filter.sortByLabel';
  static const assetFilterSortFieldLabel = 'asset.filter.sortFieldLabel';
  static const assetFilterSortOrderLabel = 'asset.filter.sortOrderLabel';
  static const assetFilterApply = 'asset.filter.apply';
  static const assetFilterSortCreated = 'asset.filter.sortCreated';
  static const assetFilterSortName = 'asset.filter.sortName';
  static const assetFilterSortBalance = 'asset.filter.sortBalance';
  static const assetFilterSortDescGeneral = 'asset.filter.sortDescGeneral';
  static const assetFilterSortAscGeneral = 'asset.filter.sortAscGeneral';
  static const assetFilterSortDescBalance = 'asset.filter.sortDescBalance';
  static const assetFilterSortAscBalance = 'asset.filter.sortAscBalance';
  static const assetFilterSortDescCombined = 'asset.filter.sortDescCombined';
  static const assetFilterSortAscCombined = 'asset.filter.sortAscCombined';

  // * Asset — Screen
  static const assetScreenTitle = 'asset.screen.title';
  static const assetScreenTabList = 'asset.screen.tabList';
  static const assetScreenTabStatistic = 'asset.screen.tabStatistic';
  static const assetScreenErrorOccurred = 'asset.screen.errorOccurred';
  static const assetScreenEmptyTitle = 'asset.screen.emptyTitle';
  static const assetScreenEmptySubtitle = 'asset.screen.emptySubtitle';
  static const assetScreenStatisticTitle = 'asset.screen.statisticTitle';
  static const assetScreenComingSoon = 'asset.screen.comingSoon';
  static const assetScreenFeatureInDevelopment =
      'asset.screen.featureInDevelopment';

  // * Asset — Statistic
  static const assetStatisticTotalBalance = 'asset.statistic.totalBalance';
  static const assetStatisticAssetCount = 'asset.statistic.assetCount';
  static const assetStatisticByType = 'asset.statistic.byType';
  static const assetStatisticNoData = 'asset.statistic.noData';
  static const assetStatisticNoDataSubtitle = 'asset.statistic.noDataSubtitle';

  // * Asset — Search
  static const assetSearchHint = 'asset.search.hint';
  static const assetSearchTitle = 'asset.search.title';
  static const assetSearchSubtitle = 'asset.search.subtitle';
  static const assetSearchNoResults = 'asset.search.noResults';
  static const assetSearchNoResultsFor = 'asset.search.noResultsFor';

  // * Asset — Upsert
  static const assetUpsertAddTitle = 'asset.upsert.addTitle';
  static const assetUpsertCopyTitle = 'asset.upsert.copyTitle';
  static const assetUpsertEditTitle = 'asset.upsert.editTitle';
  static const assetUpsertSuccess = 'asset.upsert.success';
  static const assetUpsertErrorOccurred = 'asset.upsert.errorOccurred';
  static const assetUpsertDeleteTitle = 'asset.upsert.deleteTitle';
  static const assetUpsertDeleteConfirm = 'asset.upsert.deleteConfirm';
  static const assetUpsertInUseDeleteBlocked =
      'asset.upsert.inUseDeleteBlocked';
  static const assetUpsertCancel = 'asset.upsert.cancel';
  static const assetUpsertDelete = 'asset.upsert.delete';
  static const assetUpsertTypeLabel = 'asset.upsert.typeLabel';
  static const assetUpsertTypeHint = 'asset.upsert.typeHint';
  static const assetUpsertCopyAsset = 'asset.upsert.copyAsset';
  static const assetUpsertNameLabel = 'asset.upsert.nameLabel';
  static const assetUpsertNamePlaceholder = 'asset.upsert.namePlaceholder';
  static const assetUpsertBalanceLabel = 'asset.upsert.balanceLabel';
  static const assetUpsertCurrentBalanceLabel =
      'asset.upsert.currentBalanceLabel';
  static const assetUpsertCurrentIconLabel = 'asset.upsert.currentIconLabel';
  static const assetUpsertOriginalIconLabel = 'asset.upsert.originalIconLabel';
  static const assetUpsertChangeIcon = 'asset.upsert.changeIcon';
  static const assetUpsertIconLabel = 'asset.upsert.iconLabel';
  static const assetUpsertIconHint = 'asset.upsert.iconHint';
  static const assetUpsertSaveChanges = 'asset.upsert.saveChanges';
  static const assetUpsertAddAsset = 'asset.upsert.addAsset';
  static const assetUpsertDeleteAsset = 'asset.upsert.deleteAsset';

  // ──────────────────────────────────────────────
  // * Auth
  // ──────────────────────────────────────────────
  static const authSignInTitle = 'auth.signIn.title';
  static const authSignUpTitle = 'auth.signUp.title';

  // ──────────────────────────────────────────────
  // * Backup — Screen
  // ──────────────────────────────────────────────
  static const backupScreenTitle = 'backup.screen.title';
  static const backupScreenInfoDescription = 'backup.screen.infoDescription';
  static const backupScreenCurrentData = 'backup.screen.currentData';
  static const backupScreenCategories = 'backup.screen.categories';
  static const backupScreenAssets = 'backup.screen.assets';
  static const backupScreenTransactions = 'backup.screen.transactions';
  static const backupScreenBudgets = 'backup.screen.budgets';
  static const backupScreenTotal = 'backup.screen.total';
  static const backupScreenTotalItems = 'backup.screen.totalItems';
  static const backupScreenExportTitle = 'backup.screen.exportTitle';
  static const backupScreenExportDescription =
      'backup.screen.exportDescription';
  static const backupScreenExportButton = 'backup.screen.exportButton';
  static const backupScreenImportTitle = 'backup.screen.importTitle';
  static const backupScreenImportDescription =
      'backup.screen.importDescription';
  static const backupScreenImportButton = 'backup.screen.importButton';
  static const backupScreenImportConfirmTitle =
      'backup.screen.importConfirmTitle';
  static const backupScreenImportDataLabel = 'backup.screen.importDataLabel';
  static const backupScreenImportWarning = 'backup.screen.importWarning';
  static const backupScreenImportCancel = 'backup.screen.importCancel';
  static const backupScreenImportConfirmButton =
      'backup.screen.importConfirmButton';
  static const backupScreenSaveDialogTitle = 'backup.screen.saveDialogTitle';
  static const backupScreenSuccess = 'backup.screen.success';
  static const backupScreenBackupSavedTo = 'backup.screen.backupSavedTo';
  static const backupScreenImportSuccess = 'backup.screen.importSuccess';
  static const backupScreenError = 'backup.screen.error';
  static const backupScreenErrorOccurred = 'backup.screen.errorOccurred';
  static const backupScreenReadBackupFailed = 'backup.screen.readBackupFailed';
  static const backupScreenSaveFileFailed = 'backup.screen.saveFileFailed';
  static const backupScreenAutoTitle = 'backup.screen.autoTitle';
  static const backupScreenAutoDescription = 'backup.screen.autoDescription';
  static const backupScreenAutoTime = 'backup.screen.autoTime';
  static const backupScreenAutoFrequency = 'backup.screen.autoFrequency';
  static const backupScreenAutoEnabled = 'backup.screen.autoEnabled';
  static const backupScreenAutoDisabled = 'backup.screen.autoDisabled';
  static const backupScreenCurrencyMissing = 'backup.screen.currencyMissing';
  static const backupScreenCurrencyUnsupported =
      'backup.screen.currencyUnsupported';
  static const backupScreenCurrencyLegacyWarning =
      'backup.screen.currencyLegacyWarning';
  static const backupScreenCurrencyPickLabel =
      'backup.screen.currencyPickLabel';
  static const backupScreenAutoScheduleFailed =
      'backup.screen.autoScheduleFailed';
  static const backupEncryptionExportTitle = 'backup.encryption.exportTitle';
  static const backupEncryptionExportDescription =
      'backup.encryption.exportDescription';
  static const backupEncryptionPassphraseLabel =
      'backup.encryption.passphraseLabel';
  static const backupEncryptionPassphraseConfirmLabel =
      'backup.encryption.passphraseConfirmLabel';
  static const backupEncryptionPassphraseTooShort =
      'backup.encryption.passphraseTooShort';
  static const backupEncryptionPassphraseMismatch =
      'backup.encryption.passphraseMismatch';
  static const backupEncryptionUnrecoverableWarning =
      'backup.encryption.unrecoverableWarning';
  static const backupEncryptionEncryptAndExport =
      'backup.encryption.encryptAndExport';
  static const backupEncryptionExportUnencrypted =
      'backup.encryption.exportUnencrypted';
  static const backupEncryptionUnencryptedTitle =
      'backup.encryption.unencryptedTitle';
  static const backupEncryptionUnencryptedWarning =
      'backup.encryption.unencryptedWarning';
  static const backupEncryptionUnencryptedConfirm =
      'backup.encryption.unencryptedConfirm';
  static const backupEncryptionCancel = 'backup.encryption.cancel';
  static const backupEncryptionImportTitle = 'backup.encryption.importTitle';
  static const backupEncryptionImportDescription =
      'backup.encryption.importDescription';
  static const backupEncryptionDecrypt = 'backup.encryption.decrypt';
  static const backupEncryptionWrongPassphrase =
      'backup.encryption.wrongPassphrase';
  static const backupEncryptionTruncated = 'backup.encryption.truncated';
  static const backupEncryptionUnsupported = 'backup.encryption.unsupported';
  static const backupEncryptionNotABackup = 'backup.encryption.notABackup';
  static const backupEncryptionTooLarge = 'backup.encryption.tooLarge';
  static const backupEncryptionExportTooLarge =
      'backup.encryption.exportTooLarge';
  static const backupEncryptionLegacyWarning =
      'backup.encryption.legacyWarning';
  static const backupEncryptionPickerHint = 'backup.encryption.pickerHint';
  static const backupAutoSetupTitle = 'backup.auto.setupTitle';
  static const backupAutoSetupDescription = 'backup.auto.setupDescription';
  static const backupAutoSetupWarning = 'backup.auto.setupWarning';
  static const backupAutoSetupConfirm = 'backup.auto.setupConfirm';
  static const backupAutoPausedTitle = 'backup.auto.pausedTitle';
  static const backupAutoPausedMissing = 'backup.auto.pausedMissing';
  static const backupAutoPausedUnreadable = 'backup.auto.pausedUnreadable';
  static const backupAutoSetupButton = 'backup.auto.setupButton';
  static const backupAutoChangeButton = 'backup.auto.changeButton';
  static const backupAutoLegacyNote = 'backup.auto.legacyNote';
  static const backupAutoKeySetupFailed = 'backup.auto.keySetupFailed';
  static const backupAutoKeyClearFailed = 'backup.auto.keyClearFailed';

  // ──────────────────────────────────────────────
  // * Budget — Validator
  // ──────────────────────────────────────────────
  static const budgetValidatorCategoryRequired =
      'budget.validator.categoryRequired';
  static const budgetValidatorAmountLimitRequired =
      'budget.validator.amountLimitRequired';
  static const budgetValidatorAmountLimitInvalid =
      'budget.validator.amountLimitInvalid';
  static const budgetValidatorAmountLimitPositive =
      'budget.validator.amountLimitPositive';
  static const budgetValidatorPeriodRequired =
      'budget.validator.periodRequired';
  static const budgetValidatorUlidRequired = 'budget.validator.ulidRequired';
  static const budgetValidatorCustomDatesRequired =
      'budget.validator.customDatesRequired';
  static const budgetValidatorDateRangeInvalid =
      'budget.validator.dateRangeInvalid';

  // * Budget — Filter
  static const budgetFilterTitle = 'budget.filter.title';
  static const budgetFilterReset = 'budget.filter.reset';
  static const budgetFilterPeriodLabel = 'budget.filter.periodLabel';
  static const budgetFilterPeriodAll = 'budget.filter.periodAll';
  static const budgetFilterPeriodMonthly = 'budget.filter.periodMonthly';
  static const budgetFilterPeriodWeekly = 'budget.filter.periodWeekly';
  static const budgetFilterPeriodYearly = 'budget.filter.periodYearly';
  static const budgetFilterPeriodCustom = 'budget.filter.periodCustom';
  static const budgetFilterCategoryLabel = 'budget.filter.categoryLabel';
  static const budgetFilterCategoryAll = 'budget.filter.categoryAll';
  static const budgetFilterAmountRange = 'budget.filter.amountRange';
  static const budgetFilterMin = 'budget.filter.min';
  static const budgetFilterMax = 'budget.filter.max';
  static const budgetFilterStartDateRange = 'budget.filter.startDateRange';
  static const budgetFilterFrom = 'budget.filter.from';
  static const budgetFilterTo = 'budget.filter.to';
  static const budgetFilterSortSection = 'budget.filter.sortSection';
  static const budgetFilterSortBy = 'budget.filter.sortBy';
  static const budgetFilterSortOrder = 'budget.filter.sortOrder';
  static const budgetFilterSortCreated = 'budget.filter.sortCreated';
  static const budgetFilterSortAmountLimit = 'budget.filter.sortAmountLimit';
  static const budgetFilterSortStartDate = 'budget.filter.sortStartDate';
  static const budgetFilterSortEndDate = 'budget.filter.sortEndDate';
  static const budgetFilterSortBiggest = 'budget.filter.sortBiggest';
  static const budgetFilterSortNewest = 'budget.filter.sortNewest';
  static const budgetFilterSortSmallest = 'budget.filter.sortSmallest';
  static const budgetFilterSortOldest = 'budget.filter.sortOldest';
  static const budgetFilterSortDesc = 'budget.filter.sortDesc';
  static const budgetFilterSortAsc = 'budget.filter.sortAsc';
  static const budgetFilterApply = 'budget.filter.apply';

  // * Budget — Screen
  static const budgetScreenTitle = 'budget.screen.title';
  static const budgetScreenTabAll = 'budget.screen.tabAll';
  static const budgetScreenTabMonthly = 'budget.screen.tabMonthly';
  static const budgetScreenTabWeekly = 'budget.screen.tabWeekly';
  static const budgetScreenTabYearly = 'budget.screen.tabYearly';
  static const budgetScreenTabCustom = 'budget.screen.tabCustom';
  static const budgetScreenErrorOccurred = 'budget.screen.errorOccurred';
  static const budgetScreenEmptyTitle = 'budget.screen.emptyTitle';
  static const budgetScreenEmptySubtitle = 'budget.screen.emptySubtitle';
  static const budgetCardSpentOf = 'budget.card.spentOf';
  static const budgetCardRemaining = 'budget.card.remaining';
  static const budgetCardOverspent = 'budget.card.overspent';
  static const budgetCardOverspentAtLeast = 'budget.card.overspentAtLeast';

  // * Budget — Search
  static const budgetSearchHint = 'budget.search.hint';
  static const budgetSearchTitle = 'budget.search.title';
  static const budgetSearchSubtitle = 'budget.search.subtitle';
  static const budgetSearchNoResults = 'budget.search.noResults';
  static const budgetSearchNoResultsFor = 'budget.search.noResultsFor';

  // * Budget — Upsert
  static const budgetUpsertAddTitle = 'budget.upsert.addTitle';
  static const budgetUpsertEditTitle = 'budget.upsert.editTitle';
  static const budgetUpsertSuccess = 'budget.upsert.success';
  static const budgetUpsertErrorOccurred = 'budget.upsert.errorOccurred';
  static const budgetUpsertDeleteTitle = 'budget.upsert.deleteTitle';
  static const budgetUpsertDeleteConfirm = 'budget.upsert.deleteConfirm';
  static const budgetUpsertCancel = 'budget.upsert.cancel';
  static const budgetUpsertDelete = 'budget.upsert.delete';
  static const budgetUpsertCategoryLabel = 'budget.upsert.categoryLabel';
  static const budgetUpsertCategoryHint = 'budget.upsert.categoryHint';
  static const budgetUpsertAmountLimitLabel = 'budget.upsert.amountLimitLabel';
  static const budgetUpsertAmountLimitPlaceholder =
      'budget.upsert.amountLimitPlaceholder';
  static const budgetUpsertPeriodLabel = 'budget.upsert.periodLabel';
  static const budgetUpsertPeriodHint = 'budget.upsert.periodHint';
  static const budgetUpsertPeriodMonthly = 'budget.upsert.periodMonthly';
  static const budgetUpsertPeriodWeekly = 'budget.upsert.periodWeekly';
  static const budgetUpsertPeriodYearly = 'budget.upsert.periodYearly';
  static const budgetUpsertPeriodCustom = 'budget.upsert.periodCustom';
  static const budgetUpsertStartDateLabel = 'budget.upsert.startDateLabel';
  static const budgetUpsertStartDateHint = 'budget.upsert.startDateHint';
  static const budgetUpsertEndDateLabel = 'budget.upsert.endDateLabel';
  static const budgetUpsertEndDateHint = 'budget.upsert.endDateHint';
  static const budgetUpsertSaveChanges = 'budget.upsert.saveChanges';
  static const budgetUpsertAddBudget = 'budget.upsert.addBudget';
  static const budgetUpsertDeleteBudget = 'budget.upsert.deleteBudget';

  // ──────────────────────────────────────────────
  // * Category — Validator
  // ──────────────────────────────────────────────
  static const categoryValidatorNameRequired =
      'category.validator.nameRequired';
  static const categoryValidatorNameMinLength =
      'category.validator.nameMinLength';
  static const categoryValidatorNameMaxLength =
      'category.validator.nameMaxLength';
  static const categoryValidatorTypeRequired =
      'category.validator.typeRequired';
  static const categoryValidatorUlidRequired =
      'category.validator.ulidRequired';

  // * Category — Screen
  static const categoryScreenTitle = 'category.screen.title';
  static const categoryScreenTabAll = 'category.screen.tabAll';
  static const categoryScreenTabExpense = 'category.screen.tabExpense';
  static const categoryScreenTabIncome = 'category.screen.tabIncome';
  static const categoryScreenErrorOccurred = 'category.screen.errorOccurred';
  static const categoryScreenEmptyTitle = 'category.screen.emptyTitle';
  static const categoryScreenEmptySubtitle = 'category.screen.emptySubtitle';

  // * Category — Search
  static const categorySearchHint = 'category.search.hint';
  static const categorySearchTitle = 'category.search.title';
  static const categorySearchSubtitle = 'category.search.subtitle';
  static const categorySearchNoResults = 'category.search.noResults';
  static const categorySearchNoResultsFor = 'category.search.noResultsFor';

  // * Category — Upsert
  static const categoryUpsertAddTitle = 'category.upsert.addTitle';
  static const categoryUpsertEditTitle = 'category.upsert.editTitle';
  static const categoryUpsertSuccess = 'category.upsert.success';
  static const categoryUpsertErrorOccurred = 'category.upsert.errorOccurred';
  static const categoryUpsertDeleteTitle = 'category.upsert.deleteTitle';
  static const categoryUpsertDeleteConfirm = 'category.upsert.deleteConfirm';
  static const categoryUpsertInUseDeleteBlocked =
      'category.upsert.inUseDeleteBlocked';
  static const categoryUpsertInUseTypeChangeBlocked =
      'category.upsert.inUseTypeChangeBlocked';
  static const categoryUpsertCancel = 'category.upsert.cancel';
  static const categoryUpsertDelete = 'category.upsert.delete';
  static const categoryUpsertTypeLabel = 'category.upsert.typeLabel';
  static const categoryUpsertTypeHint = 'category.upsert.typeHint';
  static const categoryUpsertTypeExpense = 'category.upsert.typeExpense';
  static const categoryUpsertTypeIncome = 'category.upsert.typeIncome';
  static const categoryUpsertParentLabel = 'category.upsert.parentLabel';
  static const categoryUpsertParentHint = 'category.upsert.parentHint';
  static const categoryUpsertParentCantBeChild =
      'category.upsert.parentCantBeChild';
  static const categoryUpsertSubCategoryOf = 'category.upsert.subCategoryOf';
  static const categoryUpsertParentCategoryLabel =
      'category.upsert.parentCategoryLabel';
  static const categoryUpsertMainCategoryDesc =
      'category.upsert.mainCategoryDesc';
  static const categoryUpsertNameLabel = 'category.upsert.nameLabel';
  static const categoryUpsertNamePlaceholder =
      'category.upsert.namePlaceholder';
  static const categoryUpsertCurrentIconLabel =
      'category.upsert.currentIconLabel';
  static const categoryUpsertChangeIcon = 'category.upsert.changeIcon';
  static const categoryUpsertIconLabel = 'category.upsert.iconLabel';
  static const categoryUpsertIconHint = 'category.upsert.iconHint';
  static const categoryUpsertColorLabel = 'category.upsert.colorLabel';
  static const categoryUpsertSaveChanges = 'category.upsert.saveChanges';
  static const categoryUpsertAddCategory = 'category.upsert.addCategory';
  static const categoryUpsertDeleteCategory = 'category.upsert.deleteCategory';

  // * Category — Filter
  static const categoryFilterTitle = 'category.filter.title';
  static const categoryFilterReset = 'category.filter.reset';
  static const categoryFilterTypeLabel = 'category.filter.typeLabel';
  static const categoryFilterTypeAll = 'category.filter.typeAll';
  static const categoryFilterParentLabel = 'category.filter.parentLabel';
  static const categoryFilterParentAll = 'category.filter.parentAll';
  static const categoryFilterIsRootOnly = 'category.filter.isRootOnly';
  static const categoryFilterSortByLabel = 'category.filter.sortByLabel';
  static const categoryFilterSortFieldLabel = 'category.filter.sortFieldLabel';
  static const categoryFilterSortOrderLabel = 'category.filter.sortOrderLabel';
  static const categoryFilterApply = 'category.filter.apply';
  static const categoryFilterSortCreated = 'category.filter.sortCreated';
  static const categoryFilterSortName = 'category.filter.sortName';
  static const categoryFilterSortNewest = 'category.filter.sortNewest';
  static const categoryFilterSortOldest = 'category.filter.sortOldest';

  // ──────────────────────────────────────────────
  // * Other — Screen
  // ──────────────────────────────────────────────
  static const otherScreenTitle = 'other.screen.title';
  static const otherScreenComingSoon = 'other.screen.comingSoon';
  static const otherScreenFeatureInDevelopment =
      'other.screen.featureInDevelopment';
  static const otherScreenSettings = 'other.screen.settings';
  static const otherScreenManageAssets = 'other.screen.manageAssets';
  static const otherScreenManageCategories = 'other.screen.manageCategories';
  static const otherScreenPassword = 'other.screen.password';
  static const otherScreenBackup = 'other.screen.backup';
  static const otherScreenHelp = 'other.screen.help';
  static const otherScreenBrandTagline = 'other.screen.brandTagline';
  static const otherScreenBrandSubtitle = 'other.screen.brandSubtitle';
  static const otherScreenAutoTransaction = 'other.screen.autoTransaction';
  static const otherScreenExport = 'other.screen.export';

  // * Other — Setting
  static const otherSettingTitle = 'other.setting.title';
  static const otherSettingAppearance = 'other.setting.appearance';
  static const otherSettingCurrency = 'other.setting.currency';
  static const otherSettingTheme = 'other.setting.theme';
  static const otherSettingThemeTitle = 'other.setting.themeTitle';
  static const otherSettingThemeSubtitle = 'other.setting.themeSubtitle';
  static const otherSettingThemeLight = 'other.setting.themeLight';
  static const otherSettingThemeDark = 'other.setting.themeDark';
  static const otherSettingThemeSystem = 'other.setting.themeSystem';
  static const otherSettingCurrencyLabel = 'other.setting.currencyLabel';
  static const otherSettingCurrencyTitle = 'other.setting.currencyTitle';
  static const otherSettingCurrencySubtitle = 'other.setting.currencySubtitle';
  static const otherSettingLanguage = 'other.setting.language';
  static const otherSettingLanguageTitle = 'other.setting.languageTitle';
  static const otherSettingLanguageSubtitle = 'other.setting.languageSubtitle';

  // ──────────────────────────────────────────────
  // * Export — Screen
  // ──────────────────────────────────────────────
  static const exportScreenTitle = 'export.screen.title';
  static const exportScreenInfoDescription = 'export.screen.infoDescription';
  static const exportScreenDateRange = 'export.screen.dateRange';
  static const exportScreenStartDate = 'export.screen.startDate';
  static const exportScreenEndDate = 'export.screen.endDate';
  static const exportScreenFilterAssets = 'export.screen.filterAssets';
  static const exportScreenFilterCategories = 'export.screen.filterCategories';
  static const exportScreenFilterAssetHint = 'export.screen.filterAssetHint';
  static const exportScreenFilterCategoryHint =
      'export.screen.filterCategoryHint';
  static const exportScreenSelectAll = 'export.screen.selectAll';
  static const exportScreenDeselectAll = 'export.screen.deselectAll';
  static const exportScreenExportButton = 'export.screen.exportButton';
  static const exportScreenExportSuccess = 'export.screen.exportSuccess';
  static const exportScreenExportSuccessDesc =
      'export.screen.exportSuccessDesc';
  static const exportScreenExportError = 'export.screen.exportError';
  static const exportScreenNoData = 'export.screen.noData';
  static const exportScreenSaveToDirectory = 'export.screen.saveToDirectory';
  static const exportScreenPickDirectory = 'export.screen.pickDirectory';
  static const exportScreenDirectoryPermissionRequired =
      'export.screen.directoryPermissionRequired';
  static const exportScreenDirectoryPermissionDesc =
      'export.screen.directoryPermissionDesc';
  static const exportScreenDirectoryNotWritable =
      'export.screen.directoryNotWritable';
  static const exportScreenDirectoryNotWritableDesc =
      'export.screen.directoryNotWritableDesc';

  // * Export — Excel sheets
  static const exportExcelSheetTransactions = 'export.excel.sheet.transactions';
  static const exportExcelSheetAssets = 'export.excel.sheet.assets';
  static const exportExcelSheetCategories = 'export.excel.sheet.categories';

  // * Export — Excel column headers
  static const exportExcelColNo = 'export.excel.col.no';
  static const exportExcelColDate = 'export.excel.col.date';
  static const exportExcelColAsset = 'export.excel.col.asset';
  static const exportExcelColAssetType = 'export.excel.col.assetType';
  static const exportExcelColCategory = 'export.excel.col.category';
  static const exportExcelColCategoryType = 'export.excel.col.categoryType';
  static const exportExcelColParentCategory = 'export.excel.col.parentCategory';
  static const exportExcelColAmount = 'export.excel.col.amount';
  static const exportExcelColDescription = 'export.excel.col.description';
  static const exportExcelColCreatedAt = 'export.excel.col.createdAt';
  static const exportExcelColName = 'export.excel.col.name';
  static const exportExcelColType = 'export.excel.col.type';
  static const exportExcelColBalance = 'export.excel.col.balance';
  static const exportExcelColIcon = 'export.excel.col.icon';
  static const exportExcelColColor = 'export.excel.col.color';

  // * Export — Excel summary rows
  static const exportExcelSummaryTotalIncome =
      'export.excel.summary.totalIncome';
  static const exportExcelSummaryTotalExpense =
      'export.excel.summary.totalExpense';
  static const exportExcelSummaryNet = 'export.excel.summary.net';
  static const exportExcelSummaryTotalBalance =
      'export.excel.summary.totalBalance';

  // * Export — Excel asset type labels
  static const exportExcelAssetTypeCash = 'export.excel.assetType.cash';
  static const exportExcelAssetTypeBank = 'export.excel.assetType.bank';
  static const exportExcelAssetTypeEWallet = 'export.excel.assetType.eWallet';
  static const exportExcelAssetTypeStock = 'export.excel.assetType.stock';
  static const exportExcelAssetTypeCrypto = 'export.excel.assetType.crypto';

  // * Export — Excel category type labels
  static const exportExcelCategoryTypeIncome =
      'export.excel.categoryType.income';
  static const exportExcelCategoryTypeExpense =
      'export.excel.categoryType.expense';

  // ──────────────────────────────────────────────
  // * Statistic — Screen
  // ──────────────────────────────────────────────
  static const statisticScreenTabExpense = 'statistic.screen.tabExpense';
  static const statisticScreenTabIncome = 'statistic.screen.tabIncome';
  static const statisticScreenErrorOccurred = 'statistic.screen.errorOccurred';
  static const statisticScreenTryAgain = 'statistic.screen.tryAgain';
  static const statisticScreenTitle = 'statistic.screen.title';
  static const statisticCommonTransactionCount =
      'statistic.common.transactionCount';
  static const statisticCommonCategoryCount = 'statistic.common.categoryCount';
  static const statisticChartTotalIncome = 'statistic.chart.totalIncome';
  static const statisticChartTotalExpense = 'statistic.chart.totalExpense';
  static const statisticChartPie = 'statistic.chart.pie';
  static const statisticChartBar = 'statistic.chart.bar';
  static const statisticChartLine = 'statistic.chart.line';
  static const statisticPeriodSelectTitle = 'statistic.period.selectTitle';
  static const statisticPeriodStartDate = 'statistic.period.startDate';
  static const statisticPeriodEndDate = 'statistic.period.endDate';
  static const statisticPeriodApply = 'statistic.period.apply';
  static const statisticPeriodWeekly = 'statistic.period.weekly';
  static const statisticPeriodMonthly = 'statistic.period.monthly';
  static const statisticPeriodYearly = 'statistic.period.yearly';
  static const statisticPeriodCustom = 'statistic.period.custom';
  static const statisticCategoryIncome = 'statistic.category.income';
  static const statisticCategoryExpense = 'statistic.category.expense';
  static const statisticTransactionCount = 'statistic.common.transactionCount';
  static const statisticEmptyIncome = 'statistic.empty.income';
  static const statisticEmptyExpense = 'statistic.empty.expense';
  static const statisticEmptyDescription = 'statistic.empty.description';
  static const statisticTotalIncome = 'statistic.chart.totalIncome';
  static const statisticTotalExpense = 'statistic.chart.totalExpense';

  // ──────────────────────────────────────────────
  // * Transaction — Validator
  // ──────────────────────────────────────────────
  static const transactionValidatorAmountRequired =
      'transaction.validator.amountRequired';
  static const transactionValidatorAmountPositive =
      'transaction.validator.amountPositive';
  static const transactionValidatorAssetRequired =
      'transaction.validator.assetRequired';
  static const transactionValidatorDescriptionMaxLength =
      'transaction.validator.descriptionMaxLength';
  static const transactionValidatorUlidRequired =
      'transaction.validator.ulidRequired';

  // * Transaction — Screen
  static const transactionScreenTabDaily = 'transaction.screen.tabDaily';
  static const transactionScreenTabMonthly = 'transaction.screen.tabMonthly';
  static const transactionScreenTabCalendar = 'transaction.screen.tabCalendar';
  static const transactionScreenErrorOccurred =
      'transaction.screen.errorOccurred';

  // * Transaction — Search
  static const transactionSearchHint = 'transaction.search.hint';
  static const transactionSearchTitle = 'transaction.search.title';
  static const transactionSearchSubtitle = 'transaction.search.subtitle';
  static const transactionSearchNoResults = 'transaction.search.noResults';
  static const transactionSearchNoResultsFor =
      'transaction.search.noResultsFor';

  // * Transaction — Upsert
  static const transactionUpsertAddTitle = 'transaction.upsert.addTitle';
  static const transactionUpsertCopyTitle = 'transaction.upsert.copyTitle';
  static const transactionUpsertEditTitle = 'transaction.upsert.editTitle';
  static const transactionUpsertSuccess = 'transaction.upsert.success';
  static const transactionUpsertErrorOccurred =
      'transaction.upsert.errorOccurred';
  static const transactionUpsertDeleteTitle = 'transaction.upsert.deleteTitle';
  static const transactionUpsertDeleteConfirm =
      'transaction.upsert.deleteConfirm';
  static const transactionUpsertCancel = 'transaction.upsert.cancel';
  static const transactionUpsertDelete = 'transaction.upsert.delete';
  static const transactionUpsertTypeExpense = 'transaction.upsert.typeExpense';
  static const transactionUpsertTypeIncome = 'transaction.upsert.typeIncome';
  static const transactionUpsertAmountLabel = 'transaction.upsert.amountLabel';
  static const transactionUpsertAmountRequired =
      'transaction.upsert.amountRequired';
  static const transactionUpsertAmountMustBePositive =
      'transaction.upsert.amountMustBePositive';
  static const transactionUpsertAssetLabel = 'transaction.upsert.assetLabel';
  static const transactionUpsertAssetHint = 'transaction.upsert.assetHint';
  static const transactionUpsertAssetRequired =
      'transaction.upsert.assetRequired';
  static const transactionUpsertAddAsset = 'transaction.upsert.addAsset';
  static const transactionUpsertCategoryLabel =
      'transaction.upsert.categoryLabel';
  static const transactionUpsertCategoryHint =
      'transaction.upsert.categoryHint';
  static const transactionUpsertAddCategory = 'transaction.upsert.addCategory';
  static const transactionUpsertMainCategory =
      'transaction.upsert.mainCategory';
  static const transactionUpsertSubCategoryOf =
      'transaction.upsert.subCategoryOf';
  static const transactionUpsertDateTimeLabel =
      'transaction.upsert.dateTimeLabel';
  static const transactionUpsertDescriptionLabel =
      'transaction.upsert.descriptionLabel';
  static const transactionUpsertDescriptionPlaceholder =
      'transaction.upsert.descriptionPlaceholder';
  static const transactionUpsertSaveChanges = 'transaction.upsert.saveChanges';
  static const transactionUpsertAddTransaction =
      'transaction.upsert.addTransaction';
  static const transactionUpsertCopyTransaction =
      'transaction.upsert.copyTransaction';
  static const transactionUpsertDeleteTransaction =
      'transaction.upsert.deleteTransaction';

  // * Transaction — BulkCopy
  static const transactionBulkCopyTitle = 'transaction.bulkCopy.title';
  static const transactionBulkCopyCopyFromLabel =
      'transaction.bulkCopy.copyFromLabel';
  static const transactionBulkCopyCopyFromHint =
      'transaction.bulkCopy.copyFromHint';
  static const transactionBulkCopySearchHint =
      'transaction.bulkCopy.searchHint';
  static const transactionBulkCopyNoDescription =
      'transaction.bulkCopy.noDescription';
  static const transactionBulkCopyNoCategory =
      'transaction.bulkCopy.noCategory';
  static const transactionBulkCopyNoTransactions =
      'transaction.bulkCopy.noTransactions';
  static const transactionBulkCopyTransactionsSelected =
      'transaction.bulkCopy.transactionsSelected';
  static const transactionBulkCopyClearAll = 'transaction.bulkCopy.clearAll';
  static const transactionBulkCopySelectToCopy =
      'transaction.bulkCopy.selectToCopy';
  static const transactionBulkCopyTransactionType =
      'transaction.bulkCopy.transactionType';
  static const transactionBulkCopyOriginal = 'transaction.bulkCopy.original';
  static const transactionBulkCopyRemove = 'transaction.bulkCopy.remove';
  static const transactionBulkCopySaveCount = 'transaction.bulkCopy.saveCount';
  static const transactionBulkCopySuccessCount =
      'transaction.bulkCopy.successCount';
  static const transactionBulkCopyPartialSuccess =
      'transaction.bulkCopy.partialSuccess';
  static const transactionBulkCopyCheckInvalidData =
      'transaction.bulkCopy.checkInvalidData';
  static const transactionBulkCopyAmountLabel =
      'transaction.bulkCopy.amountLabel';
  static const transactionBulkCopyAmountRequired =
      'transaction.bulkCopy.amountRequired';
  static const transactionBulkCopyAmountMustBePositive =
      'transaction.bulkCopy.amountMustBePositive';
  static const transactionBulkCopyAssetLabel =
      'transaction.bulkCopy.assetLabel';
  static const transactionBulkCopyAssetHint = 'transaction.bulkCopy.assetHint';
  static const transactionBulkCopyAssetRequired =
      'transaction.bulkCopy.assetRequired';
  static const transactionBulkCopyCategoryLabel =
      'transaction.bulkCopy.categoryLabel';
  static const transactionBulkCopyCategoryHint =
      'transaction.bulkCopy.categoryHint';
  static const transactionBulkCopyMainCategory =
      'transaction.bulkCopy.mainCategory';
  static const transactionBulkCopySubCategoryOf =
      'transaction.bulkCopy.subCategoryOf';
  static const transactionBulkCopyDateLabel = 'transaction.bulkCopy.dateLabel';
  static const transactionBulkCopyDescriptionLabel =
      'transaction.bulkCopy.descriptionLabel';
  static const transactionBulkCopyDescriptionPlaceholder =
      'transaction.bulkCopy.descriptionPlaceholder';
  static const transactionBulkCopyTypeExpense =
      'transaction.bulkCopy.typeExpense';
  static const transactionBulkCopyTypeIncome =
      'transaction.bulkCopy.typeIncome';
  static const transactionFilterCategory = 'transaction.filter.category';
  static const transactionFilterAsset = 'transaction.filter.asset';
  static const transactionFilterType = 'transaction.filter.type';
  static const transactionFilterRange = 'transaction.filter.range';
  static const transactionFilterMin = 'transaction.filter.min';
  static const transactionFilterMax = 'transaction.filter.max';
  static const transactionSortDate = 'transaction.sort.date';
  static const transactionSortAmount = 'transaction.sort.amount';
  static const transactionSortCreated = 'transaction.sort.created';
  static const transactionSortShortDate = 'transaction.sort.shortDate';
  static const transactionSortShortAmount = 'transaction.sort.shortAmount';
  static const transactionSortShortCreated = 'transaction.sort.shortCreated';
  static const transactionSortOrderNewest = 'transaction.sort.orderNewest';
  static const transactionSortOrderOldest = 'transaction.sort.orderOldest';
  static const transactionSortOrderLargest = 'transaction.sort.orderLargest';
  static const transactionSortOrderSmallest = 'transaction.sort.orderSmallest';
  static const transactionFilterTitle = 'transaction.filter.title';
  static const transactionFilterReset = 'transaction.filter.reset';
  static const transactionFilterDateRange = 'transaction.filter.dateRange';
  static const transactionFilterFrom = 'transaction.filter.from';
  static const transactionFilterTo = 'transaction.filter.to';
  static const transactionFilterAmountRange = 'transaction.filter.amountRange';
  static const transactionFilterAllAssets = 'transaction.filter.allAssets';
  static const transactionFilterAllCategories =
      'transaction.filter.allCategories';
  static const transactionFilterSort = 'transaction.filter.sort';
  static const transactionFilterSortBy = 'transaction.filter.sortBy';
  static const transactionFilterSortOrder = 'transaction.filter.sortOrder';
  static const transactionFilterApply = 'transaction.filter.apply';
  static const transactionDateToday = 'transaction.date.today';
  static const transactionDateYesterday = 'transaction.date.yesterday';
  static const transactionCount = 'transaction.common.count';
  static const transactionEmptyTitle = 'transaction.empty.title';
  static const transactionEmptyMonth = 'transaction.empty.month';
  static const transactionIncome = 'transaction.common.income';
  static const transactionExpense = 'transaction.common.expense';
  static const transactionTopExpense = 'transaction.summary.topExpense';
  static const transactionNoCategory = 'transaction.common.noCategory';
  static const transactionUnknownAsset = 'transaction.common.unknownAsset';

  // * Security - Lock Screen
  static const securityLockTitle = 'security.lock.title';
  static const securityLockSubtitle = 'security.lock.subtitle';
  static const securityUseBiometric = 'security.lock.useBiometric';
  static const securityUsePin = 'security.lock.usePin';
  static const securityUsePassword = 'security.lock.usePassword';
  static const securityUnlock = 'security.lock.unlock';
  static const securityAuthenticating = 'security.lock.authenticating';
  static const securityBiometricFailed = 'security.lock.biometricFailed';
  static const securityPinIncorrect = 'security.lock.pinIncorrect';
  static const securityPasswordIncorrect = 'security.lock.passwordIncorrect';
  static const securityEnterPassword = 'security.lock.enterPassword';
  static const securityLoadError = 'security.lock.loadError';
  static const securityRetry = 'security.lock.retry';
  static const securityUseDeviceCredential =
      'security.lock.useDeviceCredential';
  static const securityNoDeviceCredential = 'security.lock.noDeviceCredential';
  static const securityResetLock = 'security.lock.resetLock';
  static const securityResetLockTitle = 'security.lock.resetLockTitle';
  static const securityResetLockMessage = 'security.lock.resetLockMessage';
  static const securityResetLockConfirm = 'security.lock.resetLockConfirm';
  static const securityLockCancel = 'security.lock.cancel';
  static const securityDiagnostics = 'security.lock.diagnostics';
  static const securityCopyDiagnostics = 'security.lock.copyDiagnostics';
  static const securityDiagnosticsCopied = 'security.lock.diagnosticsCopied';

  // * Security - Settings
  static const securitySettingsTitle = 'security.settings.title';
  static const securitySettingsGeneral = 'security.settings.general';
  static const securitySettingsEnable = 'security.settings.enable';
  static const securitySettingsEnableDesc = 'security.settings.enableDesc';
  static const securitySettingsMethods = 'security.settings.methods';
  static const securitySettingsBiometric = 'security.settings.biometric';
  static const securitySettingsBiometricDesc =
      'security.settings.biometricDesc';
  static const securitySettingsBiometricUnavailable =
      'security.settings.biometricUnavailable';
  static const securitySettingsPin = 'security.settings.pin';
  static const securitySettingsPinDesc = 'security.settings.pinDesc';
  static const securitySettingsPinActive = 'security.settings.pinActive';
  static const securitySettingsPassword = 'security.settings.password';
  static const securitySettingsPasswordDesc = 'security.settings.passwordDesc';
  static const securitySettingsPasswordActive =
      'security.settings.passwordActive';
  static const securitySettingsLockBehavior = 'security.settings.lockBehavior';
  static const securitySettingsLockTrigger = 'security.settings.lockTrigger';
  static const securitySettingsAutoLock = 'security.settings.autoLock';

  // * AutoTransaction — Validator
  static const autoTransactionValidatorNameRequired =
      'autoTransaction.validator.nameRequired';
  static const autoTransactionValidatorFrequencyRequired =
      'autoTransaction.validator.frequencyRequired';
  static const autoTransactionValidatorScheduleHourInvalid =
      'autoTransaction.validator.scheduleHourInvalid';
  static const autoTransactionValidatorScheduleMinuteInvalid =
      'autoTransaction.validator.scheduleMinuteInvalid';
  static const autoTransactionValidatorDayOfWeekRequired =
      'autoTransaction.validator.dayOfWeekRequired';
  static const autoTransactionValidatorDayOfMonthRequired =
      'autoTransaction.validator.dayOfMonthRequired';
  static const autoTransactionValidatorDayOfMonthInvalid =
      'autoTransaction.validator.dayOfMonthInvalid';
  static const autoTransactionValidatorMonthOfYearRequired =
      'autoTransaction.validator.monthOfYearRequired';
  static const autoTransactionValidatorIntervalDaysRequired =
      'autoTransaction.validator.intervalDaysRequired';
  static const autoTransactionValidatorIntervalDaysInvalid =
      'autoTransaction.validator.intervalDaysInvalid';
  static const autoTransactionValidatorStartDateRequired =
      'autoTransaction.validator.startDateRequired';
  static const autoTransactionValidatorNameMaxLength =
      'autoTransaction.validator.nameMaxLength';
  static const autoTransactionValidatorDescriptionMaxLength =
      'autoTransaction.validator.descriptionMaxLength';

  // * DataCheck
  static const dataCheckTitle = 'dataCheck.title';
  static const dataCheckEmpty = 'dataCheck.empty';
  static const dataCheckIntro = 'dataCheck.intro';
  static const dataCheckUnnamed = 'dataCheck.unnamed';
  // * Diikuti `.<DataIssueKind.name>` dan `.<DataEntity.name>`
  static const dataCheckIssue = 'dataCheck.issue';
  static const dataCheckEntity = 'dataCheck.entity';

  // * AutoTransaction — Screen
  static const autoTransactionScreenTitle = 'autoTransaction.screen.title';
  static const autoTransactionScreenEmptyTitle =
      'autoTransaction.screen.emptyTitle';
  static const autoTransactionScreenEmptySubtitle =
      'autoTransaction.screen.emptySubtitle';
  static const autoTransactionScreenErrorOccurred =
      'autoTransaction.screen.errorOccurred';
  static const autoTransactionScreenSchedulerNotice =
      'autoTransaction.screen.schedulerNotice';

  // * AutoTransaction — GroupUpsert
  static const autoTransactionGroupUpsertAddTitle =
      'autoTransaction.groupUpsert.addTitle';
  static const autoTransactionGroupUpsertEditTitle =
      'autoTransaction.groupUpsert.editTitle';
  static const autoTransactionGroupUpsertNameLabel =
      'autoTransaction.groupUpsert.nameLabel';
  static const autoTransactionGroupUpsertNameHint =
      'autoTransaction.groupUpsert.nameHint';
  static const autoTransactionGroupUpsertDescriptionLabel =
      'autoTransaction.groupUpsert.descriptionLabel';
  static const autoTransactionGroupUpsertDescriptionHint =
      'autoTransaction.groupUpsert.descriptionHint';
  static const autoTransactionGroupUpsertFrequencyLabel =
      'autoTransaction.groupUpsert.frequencyLabel';
  static const autoTransactionGroupUpsertIntervalDaysLabel =
      'autoTransaction.groupUpsert.intervalDaysLabel';
  static const autoTransactionGroupUpsertIntervalDaysHint =
      'autoTransaction.groupUpsert.intervalDaysHint';
  static const autoTransactionGroupUpsertActiveDaysLabel =
      'autoTransaction.groupUpsert.activeDaysLabel';
  static const autoTransactionGroupUpsertActiveDaysAll =
      'autoTransaction.groupUpsert.activeDaysAll';
  static const autoTransactionGroupUpsertActiveDaysWeekdays =
      'autoTransaction.groupUpsert.activeDaysWeekdays';
  static const autoTransactionGroupUpsertActiveDaysWeekends =
      'autoTransaction.groupUpsert.activeDaysWeekends';
  static const autoTransactionGroupUpsertScheduleTimeLabel =
      'autoTransaction.groupUpsert.scheduleTimeLabel';
  static const autoTransactionGroupUpsertDayOfWeekLabel =
      'autoTransaction.groupUpsert.dayOfWeekLabel';
  static const autoTransactionGroupUpsertDayOfMonthLabel =
      'autoTransaction.groupUpsert.dayOfMonthLabel';
  static const autoTransactionGroupUpsertDayOfMonthHint =
      'autoTransaction.groupUpsert.dayOfMonthHint';
  static const autoTransactionGroupUpsertMonthOfYearLabel =
      'autoTransaction.groupUpsert.monthOfYearLabel';
  static const autoTransactionGroupUpsertStartDateLabel =
      'autoTransaction.groupUpsert.startDateLabel';
  static const autoTransactionGroupUpsertEndDateLabel =
      'autoTransaction.groupUpsert.endDateLabel';
  static const autoTransactionGroupUpsertSave =
      'autoTransaction.groupUpsert.save';
  static const autoTransactionGroupUpsertCancel =
      'autoTransaction.groupUpsert.cancel';
  static const autoTransactionGroupUpsertDelete =
      'autoTransaction.groupUpsert.delete';
  static const autoTransactionGroupUpsertDeleteTitle =
      'autoTransaction.groupUpsert.deleteTitle';
  static const autoTransactionGroupUpsertDeleteConfirm =
      'autoTransaction.groupUpsert.deleteConfirm';
  static const autoTransactionGroupUpsertUpsertSuccess =
      'autoTransaction.groupUpsert.upsertSuccess';
  static const autoTransactionGroupUpsertUpsertError =
      'autoTransaction.groupUpsert.upsertError';
  static const autoTransactionGroupUpsertPauseTitle =
      'autoTransaction.groupUpsert.pauseTitle';
  static const autoTransactionGroupUpsertPauseUntilLabel =
      'autoTransaction.groupUpsert.pauseUntilLabel';
  static const autoTransactionGroupUpsertPauseManual =
      'autoTransaction.groupUpsert.pauseManual';
  static const autoTransactionGroupUpsertPauseButton =
      'autoTransaction.groupUpsert.pauseButton';
  static const autoTransactionGroupUpsertResumeButton =
      'autoTransaction.groupUpsert.resumeButton';
  static const autoTransactionGroupUpsertSyncWithItemLabel =
      'autoTransaction.groupUpsert.syncWithItemLabel';
  static const autoTransactionGroupUpsertSyncWithItemHint =
      'autoTransaction.groupUpsert.syncWithItemHint';
  static const autoTransactionGroupUpsertSingleItemModeLabel =
      'autoTransaction.groupUpsert.singleItemModeLabel';
  static const autoTransactionGroupUpsertSingleItemModeHint =
      'autoTransaction.groupUpsert.singleItemModeHint';
  static const autoTransactionGroupUpsertSingleItemNameHint =
      'autoTransaction.groupUpsert.singleItemNameHint';

  // * AutoTransaction — ItemList
  static const autoTransactionItemListTitle = 'autoTransaction.itemList.title';
  static const autoTransactionItemListEmptyTitle =
      'autoTransaction.itemList.emptyTitle';
  static const autoTransactionItemListEmptySubtitle =
      'autoTransaction.itemList.emptySubtitle';
  static const autoTransactionItemListReorderHint =
      'autoTransaction.itemList.reorderHint';

  // * AutoTransaction — ItemUpsert
  static const autoTransactionItemUpsertAddTitle =
      'autoTransaction.itemUpsert.addTitle';
  static const autoTransactionItemUpsertEditTitle =
      'autoTransaction.itemUpsert.editTitle';
  static const autoTransactionItemUpsertTransactionLabel =
      'autoTransaction.itemUpsert.transactionLabel';
  static const autoTransactionItemUpsertTransactionHint =
      'autoTransaction.itemUpsert.transactionHint';
  static const autoTransactionItemUpsertSave =
      'autoTransaction.itemUpsert.save';
  static const autoTransactionItemUpsertDelete =
      'autoTransaction.itemUpsert.delete';
  static const autoTransactionItemUpsertDeleteTitle =
      'autoTransaction.itemUpsert.deleteTitle';
  static const autoTransactionItemUpsertDeleteConfirm =
      'autoTransaction.itemUpsert.deleteConfirm';
  static const autoTransactionItemUpsertUpsertSuccess =
      'autoTransaction.itemUpsert.upsertSuccess';
  static const autoTransactionItemUpsertUpsertError =
      'autoTransaction.itemUpsert.upsertError';

  // * AutoTransaction — Log
  static const autoTransactionLogTitle = 'autoTransaction.log.title';
  static const autoTransactionLogEmptyTitle = 'autoTransaction.log.emptyTitle';
  static const autoTransactionLogStatusSuccess =
      'autoTransaction.log.statusSuccess';
  static const autoTransactionLogStatusPartial =
      'autoTransaction.log.statusPartial';
  static const autoTransactionLogStatusFailed =
      'autoTransaction.log.statusFailed';
  static const autoTransactionLogStatusSkipped =
      'autoTransaction.log.statusSkipped';
  static const autoTransactionLogScheduledAt =
      'autoTransaction.log.scheduledAt';
  static const autoTransactionLogExecutedAt = 'autoTransaction.log.executedAt';
  static const autoTransactionLogSuccessCount =
      'autoTransaction.log.successCount';
  static const autoTransactionLogFailureCount =
      'autoTransaction.log.failureCount';

  // * AutoTransaction — Tile
  static const autoTransactionTileActive = 'autoTransaction.tile.active';
  static const autoTransactionTileInactive = 'autoTransaction.tile.inactive';
  static const autoTransactionTilePaused = 'autoTransaction.tile.paused';
  static const autoTransactionTileItems = 'autoTransaction.tile.items';
  static const autoTransactionTileNextRun = 'autoTransaction.tile.nextRun';
  static const autoTransactionTilePausedManually =
      'autoTransaction.tile.pausedManually';
  static const autoTransactionTilePausedUntil =
      'autoTransaction.tile.pausedUntil';
  static const autoTransactionTileSingleItem =
      'autoTransaction.tile.singleItem';
  static const autoTransactionTileEveryNDays =
      'autoTransaction.tile.everyNDays';

  // * AutoTransaction — Frequency
  static const autoTransactionFrequencyDaily =
      'autoTransaction.frequency.daily';
  static const autoTransactionFrequencyEveryNDays =
      'autoTransaction.frequency.everyNDays';
  static const autoTransactionFrequencyWeekly =
      'autoTransaction.frequency.weekly';
  static const autoTransactionFrequencyMonthly =
      'autoTransaction.frequency.monthly';
  static const autoTransactionFrequencyYearly =
      'autoTransaction.frequency.yearly';
  static const securitySettingsManage = 'security.settings.manage';
  static const securitySettingsChangePin = 'security.settings.changePin';
  static const securitySettingsChangePassword =
      'security.settings.changePassword';
  static const securitySettingsLastMethod = 'security.settings.lastMethod';
  static const securityPinDigit = 'security.pin.digit';

  // * Security - Lock Triggers
  static const securityTriggerAppClose = 'security.trigger.appClose';
  static const securityTriggerScreenOff = 'security.trigger.screenOff';
  static const securityTriggerBoth = 'security.trigger.both';

  // * Security - Auto Lock
  static const securityAutoLockImmediate = 'security.autoLock.immediate';
  static const securityAutoLock1Min = 'security.autoLock.oneMin';
  static const securityAutoLockNMin = 'security.autoLock.nMin';
  static const securityAutoLockCustom = 'security.autoLock.custom';
  static const securityAutoLockCustomTitle = 'security.autoLock.customTitle';
  static const securityAutoLockCustomHint = 'security.autoLock.customHint';
  static const securityAutoLockMinutes = 'security.autoLock.minutes';

  // * Security - PIN Setup
  static const securityPinSetup = 'security.pin.setup';
  static const securityPinSetupDesc = 'security.pin.setupDesc';
  static const securityPinConfirm = 'security.pin.confirm';
  static const securityPinConfirmDesc = 'security.pin.confirmDesc';
  static const securityPinTooShort = 'security.pin.tooShort';
  static const securityPinMismatch = 'security.pin.mismatch';
  static const securityPinSetSuccess = 'security.pin.setSuccess';

  // * Security - Password Setup
  static const securityPasswordSetup = 'security.password.setup';
  static const securityPasswordSetupDesc = 'security.password.setupDesc';
  static const securityPasswordLabel = 'security.password.label';
  static const securityPasswordConfirmLabel = 'security.password.confirmLabel';
  static const securityPasswordTooShort = 'security.password.tooShort';
  static const securityPasswordMismatch = 'security.password.mismatch';
  static const securityPasswordSetSuccess = 'security.password.setSuccess';

  // * Security - Common
  static const securityCancel = 'security.common.cancel';
  static const securitySave = 'security.common.save';
  static const securityNext = 'security.common.next';
  static const dataMigrationRoundingTitle = 'dataMigration.roundingTitle';
  static const dataMigrationRoundingIntro = 'dataMigration.roundingIntro';
  static const dataMigrationRoundingRow = 'dataMigration.roundingRow';
  static const dataMigrationOpeningShift = 'dataMigration.openingShift';
  static const dataMigrationRoundingApprove = 'dataMigration.roundingApprove';
  static const dataMigrationCancel = 'dataMigration.cancel';
  static const dataMigrationWorking = 'dataMigration.working';
  static const dataMigrationCurrencyTitle = 'dataMigration.currencyTitle';
  static const dataMigrationCurrencyIntro = 'dataMigration.currencyIntro';
  static const dataMigrationCurrencyWarning = 'dataMigration.currencyWarning';
  static const dataMigrationCurrencyHint = 'dataMigration.currencyHint';
  static const dataMigrationBalances = 'dataMigration.balances';
  static const dataMigrationAmounts = 'dataMigration.amounts';
  static const dataMigrationProceed = 'dataMigration.proceed';
  static const dataMigrationFailedTitle = 'dataMigration.failedTitle';
  static const dataMigrationUnchanged = 'dataMigration.unchanged';
  static const dataMigrationFailureBusy = 'dataMigration.failureBusy';
  static const dataMigrationFailureCurrencyNotChosen =
      'dataMigration.failureCurrencyNotChosen';
  static const dataMigrationFailureRoundingDeclined =
      'dataMigration.failureRoundingDeclined';
  static const dataMigrationFailureIdCollision =
      'dataMigration.failureIdCollision';
  static const dataMigrationFailureAmountNotConvertible =
      'dataMigration.failureAmountNotConvertible';
  static const dataMigrationFailureVerificationFailed =
      'dataMigration.failureVerificationFailed';
  static const dataMigrationFailureUnknown = 'dataMigration.failureUnknown';
  static const dataMigrationRetry = 'dataMigration.retry';
  static const dataMigrationShareCopy = 'dataMigration.shareCopy';
  static const dataMigrationReportTitle = 'dataMigration.reportTitle';
  static const dataMigrationReportOpening = 'dataMigration.reportOpening';
  static const dataMigrationReportRounding = 'dataMigration.reportRounding';
  static const dataMigrationReportIssues = 'dataMigration.reportIssues';
  static const dataMigrationReportCopy = 'dataMigration.reportCopy';
  static const dataMigrationOpen = 'dataMigration.open';
  static const dataMigrationUnencryptedTitle = 'dataMigration.unencryptedTitle';
  static const dataMigrationUnencryptedWarning =
      'dataMigration.unencryptedWarning';
  static const dataMigrationShare = 'dataMigration.share';
  static const dataMigrationShareFailed = 'dataMigration.shareFailed';
  static const dataMigrationCopiesTitle = 'dataMigration.copiesTitle';
  static const dataMigrationCopiesEmpty = 'dataMigration.copiesEmpty';
  static const dataMigrationDelete = 'dataMigration.delete';
  static const dataMigrationDeleteCopy = 'dataMigration.deleteCopy';
  static const dataMigrationMissedTitle = 'dataMigration.missedTitle';
  static const dataMigrationMissedIntro = 'dataMigration.missedIntro';
  static const dataMigrationMissedCount = 'dataMigration.missedCount';
  static const dataMigrationMissedRecord = 'dataMigration.missedRecord';
  static const dataMigrationMissedSkip = 'dataMigration.missedSkip';
  static const dataMigrationMissedDone = 'dataMigration.missedDone';
  static const dataMigrationMissedFailed = 'dataMigration.missedFailed';
  static const dataMigrationMissedIncomplete = 'dataMigration.missedIncomplete';
  static const dataMigrationMissedOpenItems = 'dataMigration.missedOpenItems';
  static const dataMigrationLaunchFailed = 'dataMigration.launchFailed';
  static const dataCheckFixIncomeTitle = 'dataCheck.fixIncomeTitle';
  static const dataCheckFixIsIncome = 'dataCheck.fixIsIncome';
  static const dataCheckFixIsExpense = 'dataCheck.fixIsExpense';
  static const dataCheckFixLater = 'dataCheck.fixLater';
  static const dataCheckFixExpenseTitle = 'dataCheck.fixExpenseTitle';
  static const dataCheckFixKeepBalance = 'dataCheck.fixKeepBalance';
  static const dataCheckFixReduceBalance = 'dataCheck.fixReduceBalance';
  static const dataCheckOrphanTitle = 'dataCheck.orphanTitle';
  static const dataCheckOrphanNote = 'dataCheck.orphanNote';
  static const dataCheckOrphanSelectAll = 'dataCheck.orphanSelectAll';
  static const dataCheckOrphanAsset = 'dataCheck.orphanAsset';
  static const dataCheckOrphanMove = 'dataCheck.orphanMove';
  static const dataCheckOrphanDelete = 'dataCheck.orphanDelete';
  static const dataCheckOrphanDeleteConfirm = 'dataCheck.orphanDeleteConfirm';
  static const dataCheckOrphanEmpty = 'dataCheck.orphanEmpty';
  static const dataMigrationRestore = 'dataMigration.restore';
  static const dataMigrationRestoreTitle = 'dataMigration.restoreTitle';
  static const dataMigrationRestoreWarning = 'dataMigration.restoreWarning';
  static const dataMigrationRestoring = 'dataMigration.restoring';
  static const dataMigrationReopenFailed = 'dataMigration.reopenFailed';
  static const dataMigrationRestoreBusy = 'dataMigration.restoreBusy';
  static const dataMigrationRestoreUnreadable =
      'dataMigration.restoreUnreadable';
  static const dataMigrationCopyBeforeUpdate = 'dataMigration.copyBeforeUpdate';
  static const dataMigrationCopyBeforeRestore =
      'dataMigration.copyBeforeRestore';
  static const assetUpsertInUseByAutoBlocked = 'assetUpsert.inUseByAutoBlocked';
  static const categoryUpsertInUseByAutoBlocked =
      'categoryUpsert.inUseByAutoBlocked';
  static const autoTransactionItemUpsertIncomplete =
      'autoTransaction.itemUpsert.incomplete';
  static const autoTransactionValidatorAmountTooLarge =
      'autoTransaction.validator.amountTooLarge';
  static const dataMigrationCopiesTotal = 'dataMigration.copiesTotal';
  static const currencyLabel = 'currency.label';
  static const currencyNewAmountNeeded = 'currency.newAmountNeeded';
  static const currencyAssetLocked = 'currency.assetLocked';
  static const currencyEstimate = 'currency.estimate';
  static const currencyRatesMissing = 'currency.ratesMissing';
  static const currencyMixed = 'currency.mixed';
  static const currencyBudgetUnknown = 'currency.budgetUnknown';
  static const currencyOrphanOnly = 'currency.orphanOnly';
  static const currencyMainChanged = 'currency.mainChanged';
  static const currencyChangeFailed = 'currency.changeFailed';
  static const currencyEmptyAssetsAsk = 'currency.emptyAssetsAsk';
  static const currencyEmptyAssetsChange = 'currency.emptyAssetsChange';
  static const currencyEmptyAssetsKeep = 'currency.emptyAssetsKeep';
  static const currencyListNotFiltered = 'currency.listNotFiltered';
  static const exportExcelColCurrency = 'export.excel.col.currency';
  static const assetMessageCurrencyLocked = 'assetMessage.currencyLocked';
  static const assetMessageNewBalance = 'assetMessage.newBalance';
  static const assetMessageCreated = 'assetMessage.created';
  static const assetMessageCreateFailed = 'assetMessage.createFailed';
  static const assetMessageLoadFailed = 'assetMessage.loadFailed';
  static const assetMessageNotFound = 'assetMessage.notFound';
  static const assetMessageUpdated = 'assetMessage.updated';
  static const assetMessageUpdateFailed = 'assetMessage.updateFailed';
  static const assetMessageDeleted = 'assetMessage.deleted';
  static const assetMessageDeleteFailed = 'assetMessage.deleteFailed';
  static const assetBatchBatchTitle = 'assetBatch.batchTitle';
  static const assetBatchBatchSearch = 'assetBatch.batchSearch';
  static const categoryMessageParentNotFound = 'categoryMessage.parentNotFound';
  static const categoryMessageNestedSub = 'categoryMessage.nestedSub';
  static const categoryMessageTypeMismatch = 'categoryMessage.typeMismatch';
  static const categoryMessageCreated = 'categoryMessage.created';
  static const categoryMessageCreateFailed = 'categoryMessage.createFailed';
  static const categoryMessageLoadFailed = 'categoryMessage.loadFailed';
  static const categoryMessageNotFound = 'categoryMessage.notFound';
  static const categoryMessageSelfParent = 'categoryMessage.selfParent';
  static const categoryMessageHasChildrenCannotNest =
      'categoryMessage.hasChildrenCannotNest';
  static const categoryMessageUpdated = 'categoryMessage.updated';
  static const categoryMessageUpdateFailed = 'categoryMessage.updateFailed';
  static const categoryMessageHasChildrenCannotDelete =
      'categoryMessage.hasChildrenCannotDelete';
  static const categoryMessageDeleted = 'categoryMessage.deleted';
  static const categoryMessageDeleteFailed = 'categoryMessage.deleteFailed';
  static const categoryMessageParentsFailed = 'categoryMessage.parentsFailed';
  static const categoryMessageChildCheckFailed =
      'categoryMessage.childCheckFailed';
  static const categoryBatchBatchTitle = 'categoryBatch.batchTitle';
  static const categoryBatchBatchSearch = 'categoryBatch.batchSearch';
  static const transactionMessageKindMismatch =
      'transactionMessage.kindMismatch';
  static const transactionMessageOrphanCurrency =
      'transactionMessage.orphanCurrency';
  static const transactionMessageNewAmount = 'transactionMessage.newAmount';
  static const transactionMessageInvalidAmount =
      'transactionMessage.invalidAmount';
  static const transactionMessageCreatedMany = 'transactionMessage.createdMany';
  static const transactionMessageCreatedPartly =
      'transactionMessage.createdPartly';
  static const transactionMessageAssetNotFound =
      'transactionMessage.assetNotFound';
  static const transactionMessageCategoryNotFound =
      'transactionMessage.categoryNotFound';
  static const transactionMessageCreated = 'transactionMessage.created';
  static const transactionMessageCreateFailed =
      'transactionMessage.createFailed';
  static const transactionMessageLoadFailed = 'transactionMessage.loadFailed';
  static const transactionMessageNotFound = 'transactionMessage.notFound';
  static const transactionMessageUpdated = 'transactionMessage.updated';
  static const transactionMessageUpdateFailed =
      'transactionMessage.updateFailed';
  static const transactionMessageDeleted = 'transactionMessage.deleted';
  static const transactionMessageDeleteFailed =
      'transactionMessage.deleteFailed';
  static const transactionMessageStatisticFailed =
      'transactionMessage.statisticFailed';
  static const transactionBatchBatchTitle = 'transactionBatch.batchTitle';
  static const transactionBatchBatchSearch = 'transactionBatch.batchSearch';
  static const transactionSortActive = 'transactionSort.active';
  static const transactionSortTransactionDate =
      'transactionSort.transactionDate';
  static const transactionSortCreatedAt = 'transactionSort.createdAt';
  static const transactionBulkAndMore = 'transactionBulk.andMore';
  static const transactionBulkNeedsFix = 'transactionBulk.needsFix';
  static const budgetMessageCustomDates = 'budgetMessage.customDates';
  static const budgetMessageEndBeforeStart = 'budgetMessage.endBeforeStart';
  static const budgetMessageLimitPositive = 'budgetMessage.limitPositive';
  static const budgetMessageCategoryNotFound = 'budgetMessage.categoryNotFound';
  static const budgetMessageCreated = 'budgetMessage.created';
  static const budgetMessageCreateFailed = 'budgetMessage.createFailed';
  static const budgetMessageLoadFailed = 'budgetMessage.loadFailed';
  static const budgetMessageNotFound = 'budgetMessage.notFound';
  static const budgetMessageNewLimit = 'budgetMessage.newLimit';
  static const budgetMessageUpdated = 'budgetMessage.updated';
  static const budgetMessageUpdateFailed = 'budgetMessage.updateFailed';
  static const budgetMessageDeleted = 'budgetMessage.deleted';
  static const budgetMessageDeleteFailed = 'budgetMessage.deleteFailed';
  static const budgetMessageSpentFailed = 'budgetMessage.spentFailed';
  static const autoMessageFailed = 'autoMessage.failed';
  static const autoMessageNameTooLong = 'autoMessage.nameTooLong';
  static const autoMessageSameTimeLimit = 'autoMessage.sameTimeLimit';
  static const autoMessageAssetNotFound = 'autoMessage.assetNotFound';
  static const autoMessageNewAmount = 'autoMessage.newAmount';
  static const autoMessageCategoryNotFound = 'autoMessage.categoryNotFound';
  static const autoMessageKindMismatch = 'autoMessage.kindMismatch';
  static const autoMessageInvalidAmount = 'autoMessage.invalidAmount';
  static const autoMessageFixSchedule = 'autoMessage.fixSchedule';
  static const autoMessageGroupCreated = 'autoMessage.groupCreated';
  static const autoMessageGroupNotFound = 'autoMessage.groupNotFound';
  static const autoMessageGroupUpdated = 'autoMessage.groupUpdated';
  static const autoMessageGroupDeleted = 'autoMessage.groupDeleted';
  static const autoMessageGroupsFailed = 'autoMessage.groupsFailed';
  static const autoMessageItemLimit = 'autoMessage.itemLimit';
  static const autoMessageItemAdded = 'autoMessage.itemAdded';
  static const autoMessageItemNotFound = 'autoMessage.itemNotFound';
  static const autoMessageItemUpdated = 'autoMessage.itemUpdated';
  static const autoMessageItemDeleted = 'autoMessage.itemDeleted';
  static const autoMessageOrderSaved = 'autoMessage.orderSaved';
  static const autoMessagePaused = 'autoMessage.paused';
  static const autoMessageResumed = 'autoMessage.resumed';
  static const autoMessageChooseMissed = 'autoMessage.chooseMissed';
  static const autoMessageActivated = 'autoMessage.activated';
  static const autoMessageDeactivated = 'autoMessage.deactivated';
  static const autoMessagePendingFailed = 'autoMessage.pendingFailed';
  static const autoMessageLogSaveFailed = 'autoMessage.logSaveFailed';
  static const autoMessageLogNotFound = 'autoMessage.logNotFound';
  static const autoMessageLogDeleted = 'autoMessage.logDeleted';
  static const autoGroupBatchBatchTitle = 'autoGroupBatch.batchTitle';
  static const autoGroupBatchBatchSearch = 'autoGroupBatch.batchSearch';
  static const autoItemBatchBatchTitle = 'autoItemBatch.batchTitle';
  static const autoItemBatchBatchSearch = 'autoItemBatch.batchSearch';
  static const autoLogBatchBatchTitle = 'autoLogBatch.batchTitle';
  static const autoLogBatchBatchSearch = 'autoLogBatch.batchSearch';
  static const autoTileItems = 'autoTile.items';
  static const autoTileLog = 'autoTile.log';
  static const autoNotificationChannel = 'autoNotification.channel';
  static const autoNotificationWarningChannel =
      'autoNotification.warningChannel';
  static const autoNotificationErrorChannel = 'autoNotification.errorChannel';
  static const autoNotificationSuccessTitle = 'autoNotification.successTitle';
  static const autoNotificationPartialTitle = 'autoNotification.partialTitle';
  static const autoNotificationFailedTitle = 'autoNotification.failedTitle';
  static const autoNotificationSkippedTitle = 'autoNotification.skippedTitle';
  static const autoNotificationSuccessBody = 'autoNotification.successBody';
  static const autoNotificationPartialBody = 'autoNotification.partialBody';
  static const autoNotificationFailedBody = 'autoNotification.failedBody';
  static const autoNotificationSkippedBody = 'autoNotification.skippedBody';
  static const autoNotificationChannelAbout = 'autoNotification.channelAbout';
  static const autoNotificationWarningAbout = 'autoNotification.warningAbout';
  static const autoNotificationErrorAbout = 'autoNotification.errorAbout';
  static const backupMessageExported = 'backupMessage.exported';
  static const backupMessageImported = 'backupMessage.imported';
  static const backupMessageSummaryFailed = 'backupMessage.summaryFailed';
  static const backupMessageExportFailed = 'backupMessage.exportFailed';
  static const backupMessageImportFailed = 'backupMessage.importFailed';
  static const backupDirectoryPermissionTitle =
      'backupDirectory.permissionTitle';
  static const backupDirectoryPermissionBody = 'backupDirectory.permissionBody';
  static const backupDirectoryPickTitle = 'backupDirectory.pickTitle';
  static const backupDirectoryDeniedTitle = 'backupDirectory.deniedTitle';
  static const backupDirectoryDeniedBody = 'backupDirectory.deniedBody';
  static const backupDirectorySaveTo = 'backupDirectory.saveTo';
  static const backupDirectoryPick = 'backupDirectory.pick';
  static const backupNotificationSuccessTitle =
      'backupNotification.successTitle';
  static const backupNotificationSuccessBody = 'backupNotification.successBody';
  static const backupNotificationFailureTitle =
      'backupNotification.failureTitle';
  static const backupNotificationFailureBody = 'backupNotification.failureBody';
  static const backupNotificationKeyMissingReason =
      'backupNotification.keyMissingReason';
  static const backupNotificationKeyUnreadableReason =
      'backupNotification.keyUnreadableReason';
  static const backupNotificationTooLargeReason =
      'backupNotification.tooLargeReason';
  static const backupNotificationBusyReason = 'backupNotification.busyReason';
  static const backupNotificationNotMigratedReason =
      'backupNotification.notMigratedReason';
  static const backupNotificationOtherReason = 'backupNotification.otherReason';
  static const exportMessageEncodeFailed = 'exportMessage.encodeFailed';
  static const exportMessageDone = 'exportMessage.done';
  static const exportMessageAssetsFailed = 'exportMessage.assetsFailed';
  static const exportMessageCategoriesFailed = 'exportMessage.categoriesFailed';
  static const exportMessageFailed = 'exportMessage.failed';
  static const sharedMessageDeleted = 'sharedMessage.deleted';
  static const sharedMessageDeleteFailed = 'sharedMessage.deleteFailed';
  static const sharedMessageDone = 'sharedMessage.done';
  static const sharedMessageCancel = 'sharedMessage.cancel';
  static const statisticEmptyNoIncome = 'statisticEmpty.noIncome';
  static const statisticEmptyNoExpense = 'statisticEmpty.noExpense';
  static const statisticEmptyHint = 'statisticEmpty.hint';
  static const currencyShortBillion = 'currencyShort.billion';
  static const currencyShortMillion = 'currencyShort.million';
  static const currencyShortThousand = 'currencyShort.thousand';
  static const assetMessageDeletedMany = 'assetMessage.deletedMany';
  static const categoryMessageDeletedMany = 'categoryMessage.deletedMany';
  static const transactionMessageDeletedMany = 'transactionMessage.deletedMany';
  static const autoMessageGroupsDeletedMany = 'autoMessage.groupsDeletedMany';
  static const autoMessageItemsDeletedMany = 'autoMessage.itemsDeletedMany';
  static const autoMessageLogsDeletedMany = 'autoMessage.logsDeletedMany';
}
