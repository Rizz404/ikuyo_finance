import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:ikuyo_finance/features/budget/models/get_budgets_params.dart';
import 'package:ikuyo_finance/shared/widgets/rate_note.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/core/extensions/navigator_extension.dart';
import 'package:ikuyo_finance/core/extensions/theme_extension.dart';
import 'package:ikuyo_finance/features/budget/bloc/budget_bloc.dart';
import 'package:ikuyo_finance/features/budget/models/budget.dart';
import 'package:ikuyo_finance/features/budget/widgets/budget_card.dart';
import 'package:ikuyo_finance/features/budget/widgets/budget_filter_sheet.dart';
import 'package:ikuyo_finance/features/category/bloc/category_bloc.dart';
import 'package:ikuyo_finance/shared/widgets/app_text.dart';
import 'package:ikuyo_finance/shared/widgets/load_more_listener.dart';
import 'package:ikuyo_finance/shared/widgets/screen_wrapper.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  BudgetPeriod? _currentFilter;

  @override
  void initState() {
    super.initState();
    // * Urutannya sama dengan tab; dibuka lagi di tab yang terakhir dimuat
    const periods = [
      null,
      BudgetPeriod.monthly,
      BudgetPeriod.weekly,
      BudgetPeriod.yearly,
      BudgetPeriod.custom,
    ];
    _currentFilter = context.read<BudgetBloc>().state.currentTabPeriod;
    _tabController = TabController(
      length: periods.length,
      vsync: this,
      initialIndex: periods.indexOf(_currentFilter),
    );
    _tabController.addListener(_onTabChanged);
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;

    final newFilter = switch (_tabController.index) {
      0 => null, // * Semua
      1 => BudgetPeriod.monthly,
      2 => BudgetPeriod.weekly,
      3 => BudgetPeriod.yearly,
      4 => BudgetPeriod.custom,
      _ => null,
    };

    if (newFilter != _currentFilter) {
      _currentFilter = newFilter;
      context.read<BudgetBloc>().add(BudgetFetched(period: newFilter));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BudgetBloc, BudgetState>(
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            title: AppText(
              LocaleKeys.budgetScreenTitle.tr(),
              style: AppTextStyle.titleLarge,
              fontWeight: FontWeight.bold,
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.search),
                onPressed: () => context.pushToSearchBudget(),
              ),
              IconButton(
                icon: Badge(
                  isLabelVisible: state.hasActiveFilters,
                  child: const Icon(Icons.filter_list),
                ),
                onPressed: () => _showFilterSheet(context, state),
              ),
            ],
            bottom: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                Tab(text: LocaleKeys.budgetScreenTabAll.tr()),
                Tab(text: LocaleKeys.budgetScreenTabMonthly.tr()),
                Tab(text: LocaleKeys.budgetScreenTabWeekly.tr()),
                Tab(text: LocaleKeys.budgetScreenTabYearly.tr()),
                Tab(text: LocaleKeys.budgetScreenTabCustom.tr()),
              ],
            ),
          ),
          body: ScreenWrapper(
            child: Column(
              children: [
                MixedCurrencyNote(
                  show:
                      state.currentSortBy == BudgetSortBy.amountLimit ||
                      state.currentMinAmountLimit != null ||
                      state.currentMaxAmountLimit != null,
                ),
                Expanded(child: _buildBody(context, state)),
              ],
            ),
          ),
          floatingActionButton: FloatingActionButton(
            heroTag: 'budget_fab',
            onPressed: () => context.pushToAddBudget(),
            child: const Icon(Icons.add),
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, BudgetState state) {
    // * Handle loading state
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // * Handle error state
    if (state.status == BudgetStatus.failure) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: context.colorScheme.error,
            ),
            const SizedBox(height: 16),
            AppText(
              state.errorMessage ?? LocaleKeys.budgetScreenErrorOccurred.tr(),
              style: AppTextStyle.bodyMedium,
              color: context.colorScheme.error,
            ),
          ],
        ),
      );
    }

    // * Handle empty state
    if (state.budgets.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.account_balance_wallet_outlined,
              size: 64,
              color: context.colorScheme.outline,
            ),
            const SizedBox(height: 16),
            AppText(
              LocaleKeys.budgetScreenEmptyTitle.tr(),
              style: AppTextStyle.bodyLarge,
              color: context.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            AppText(
              LocaleKeys.budgetScreenEmptySubtitle.tr(),
              style: AppTextStyle.bodySmall,
              color: context.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      );
    }

    // * Success state - ListView dengan BudgetCard
    return RefreshIndicator(
      onRefresh: () async =>
          context.read<BudgetBloc>().add(const BudgetRefreshed()),
      child: LoadMoreListener(
        canLoadMore: !state.hasReachedMax && !state.isLoadingMore,
        onLoadMore: () =>
            context.read<BudgetBloc>().add(const BudgetFetchedMore()),
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: state.budgets.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final budget = state.budgets[index];
            return BudgetCard(
              budget: budget,
              progress: state.progress[budget.ulid],
            );
          },
        ),
      ),
    );
  }

  void _showFilterSheet(BuildContext context, BudgetState state) {
    final categoryState = context.read<CategoryBloc>().state;

    BudgetFilterSheet.show(
      context: context,
      categories: categoryState.categories,
      initialFilter: BudgetFilterData(
        period: state.currentPeriodFilter,
        categoryUlid: state.currentCategoryFilter,
        minAmountLimit: state.currentMinAmountLimit,
        maxAmountLimit: state.currentMaxAmountLimit,
        startDateFrom: state.currentStartDateFrom,
        startDateTo: state.currentStartDateTo,
        sortBy: state.currentSortBy,
        sortOrder: state.currentSortOrder,
      ),
      onApplyFilter: (filterData) {
        // * Apply filters
        context.read<BudgetBloc>().add(
          BudgetFiltered(
            period: filterData.period,
            categoryUlid: filterData.categoryUlid,
            minAmountLimit: filterData.minAmountLimit,
            maxAmountLimit: filterData.maxAmountLimit,
            startDateFrom: filterData.startDateFrom,
            startDateTo: filterData.startDateTo,
          ),
        );
        // * Apply sort
        context.read<BudgetBloc>().add(
          BudgetSorted(
            sortBy: filterData.sortBy,
            sortOrder: filterData.sortOrder,
          ),
        );
      },
      onReset: () {
        // * Clear all filters via bloc event
        context.read<BudgetBloc>().add(const BudgetFilterCleared());
      },
    );
  }
}
