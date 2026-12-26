import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:ikuyo_finance/features/asset/models/get_assets_params.dart';
import 'package:ikuyo_finance/shared/widgets/rate_note.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ikuyo_finance/core/locale/locale_keys.dart';
import 'package:ikuyo_finance/core/extensions/navigator_extension.dart';
import 'package:ikuyo_finance/core/extensions/theme_extension.dart';
import 'package:ikuyo_finance/core/utils/toast_helper.dart';
import 'package:ikuyo_finance/features/asset/bloc/asset_bloc.dart';
import 'package:ikuyo_finance/features/asset/models/asset.dart';
import 'package:ikuyo_finance/features/asset/widgets/asset_card.dart';
import 'package:ikuyo_finance/features/asset/widgets/asset_filter_sheet.dart';
import 'package:ikuyo_finance/features/asset/widgets/asset_statistic_view.dart';
import 'package:ikuyo_finance/shared/widgets/app_batch_delete_dialog.dart';
import 'package:ikuyo_finance/shared/widgets/app_text.dart';
import 'package:ikuyo_finance/shared/widgets/load_more_listener.dart';
import 'package:ikuyo_finance/shared/widgets/screen_wrapper.dart';

class AssetScreen extends StatefulWidget {
  const AssetScreen({super.key});

  @override
  State<AssetScreen> createState() => _AssetScreenState();
}

class _AssetScreenState extends State<AssetScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AssetBloc, AssetState>(
      listenWhen: (prev, curr) => curr.writeStatus != prev.writeStatus,
      listener: (context, state) {
        if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
        final action = state.writeAction;
        if (action != AssetWriteAction.delete &&
            action != AssetWriteAction.batchDelete) {
          return;
        }
        if (state.writeStatus == AssetWriteStatus.success) {
          ToastHelper.instance.showSuccess(
            context: context,
            title:
                state.writeSuccessMessage ??
                LocaleKeys.sharedMessageDeleted.tr(),
          );
          context.read<AssetBloc>().add(const AssetWriteStatusReset());
        } else if (state.writeStatus == AssetWriteStatus.failure) {
          ToastHelper.instance.showError(
            context: context,
            title:
                state.writeErrorMessage ??
                LocaleKeys.sharedMessageDeleteFailed.tr(),
          );
          context.read<AssetBloc>().add(const AssetWriteStatusReset());
        }
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            title: AppText(
              LocaleKeys.assetScreenTitle.tr(),
              style: AppTextStyle.titleLarge,
              fontWeight: FontWeight.bold,
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.search),
                onPressed: () => context.pushToSearchAsset(),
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
              tabs: [
                Tab(text: LocaleKeys.assetScreenTabList.tr()),
                Tab(text: LocaleKeys.assetScreenTabStatistic.tr()),
              ],
            ),
          ),
          body: TabBarView(
            controller: _tabController,
            children: [
              // * Tab 1: Daftar Aset
              ScreenWrapper(
                child: Column(
                  children: [
                    // * Daftarnya hanya perlu keterangan kalau nominal
                    // * dibandingkan
                    MixedCurrencyNote(
                      show:
                          state.currentSortBy == AssetSortBy.balance ||
                          state.currentMinBalance != null ||
                          state.currentMaxBalance != null,
                    ),
                    Expanded(child: _buildListView(context, state)),
                  ],
                ),
              ),
              // * Tab 2: Statistik
              ScreenWrapper(child: _AssetStatisticTab(state: state)),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            heroTag: 'asset_fab',
            onPressed: () => context.pushToAddAsset(),
            child: const Icon(Icons.add),
          ),
        );
      },
    );
  }

  Widget _buildListView(BuildContext context, AssetState state) {
    // * Handle loading state
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // * Handle error state
    if (state.status == AssetStatus.failure) {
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
              state.errorMessage ?? LocaleKeys.assetScreenErrorOccurred.tr(),
              style: AppTextStyle.bodyMedium,
              color: context.colorScheme.error,
            ),
          ],
        ),
      );
    }

    // * Handle empty state
    if (state.assets.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.account_balance_wallet_outlined,
              size: 64,
              color: context.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            AppText(
              LocaleKeys.assetScreenEmptyTitle.tr(),
              style: AppTextStyle.bodyLarge,
              color: context.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            AppText(
              LocaleKeys.assetScreenEmptySubtitle.tr(),
              style: AppTextStyle.bodySmall,
              color: context.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      );
    }

    // * Success state - ListView dengan AssetCard
    return RefreshIndicator(
      onRefresh: () async =>
          context.read<AssetBloc>().add(const AssetRefreshed()),
      child: LoadMoreListener(
        canLoadMore: !state.hasReachedMax && !state.isLoadingMore,
        onLoadMore: () =>
            context.read<AssetBloc>().add(const AssetFetchedMore()),
        child: ListView.separated(
          itemCount: state.assets.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final asset = state.assets[index];
            return AssetCard(
              asset: asset,
              onLongPress: () =>
                  _openBatchDeleteDialog(context, state.assets, asset),
            );
          },
        ),
      ),
    );
  }

  void _openBatchDeleteDialog(
    BuildContext context,
    List<Asset> assets,
    Asset initialSelected,
  ) {
    AppBatchDeleteDialog.show<Asset>(
      context: context,
      title: LocaleKeys.assetBatchBatchTitle.tr(),
      items: assets,
      getId: (a) => a.ulid,
      searchStringOf: (a) => a.name,
      initialSelectedId: initialSelected.ulid,
      searchHint: LocaleKeys.assetBatchBatchSearch.tr(),
      itemBuilder: (asset, isSelected, onToggle) =>
          AssetCard(asset: asset, onTap: onToggle),
      onDelete: (selected) {
        final ulids = selected.map((a) => a.ulid).toList();
        context.read<AssetBloc>().add(AssetBatchDeleted(ulids: ulids));
      },
    );
  }

  void _showFilterSheet(BuildContext context, AssetState state) {
    AssetFilterSheet.show(
      context: context,
      initialFilter: AssetFilterData(
        type: state.currentTypeFilter,
        minBalance: state.currentMinBalance,
        maxBalance: state.currentMaxBalance,
        sortBy: state.currentSortBy,
        sortOrder: state.currentSortOrder,
      ),
      onApplyFilter: (filterData) {
        // * Apply filters
        context.read<AssetBloc>().add(
          AssetFiltered(
            type: filterData.type,
            minBalance: filterData.minBalance,
            maxBalance: filterData.maxBalance,
          ),
        );
        // * Apply sort
        context.read<AssetBloc>().add(
          AssetSorted(
            sortBy: filterData.sortBy,
            sortOrder: filterData.sortOrder,
          ),
        );
      },
      onReset: () {
        // * Clear all filters via bloc event
        context.read<AssetBloc>().add(const AssetFilterCleared());
      },
    );
  }
}

// * Statistik butuh seluruh aset, bukan hanya halaman pertama (AAOB-3):
// * muat halaman berikutnya sampai habis selama tab ini tampil
class _AssetStatisticTab extends StatelessWidget {
  final AssetState state;

  const _AssetStatisticTab({required this.state});

  @override
  Widget build(BuildContext context) {
    if (state.status == AssetStatus.success && !state.hasReachedMax) {
      final bloc = context.read<AssetBloc>();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (bloc.isClosed) return;
        final s = bloc.state;
        if (s.status == AssetStatus.success && !s.hasReachedMax) {
          bloc.add(const AssetFetchedMore());
        }
      });
    }
    if (!state.hasReachedMax && state.status != AssetStatus.failure) {
      return const Center(child: CircularProgressIndicator());
    }
    return AssetStatisticView(assets: state.assets);
  }
}
