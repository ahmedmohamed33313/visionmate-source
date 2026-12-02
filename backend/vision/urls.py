from django.urls import path

from .views import AnalyzeView, HistoryDetailView, HistoryImageView, HistoryListView, SpeakView

urlpatterns = [
    path("speak/", SpeakView.as_view(), name="speak"),
    path("analyze/", AnalyzeView.as_view(), name="analyze"),
    path("history/", HistoryListView.as_view(), name="history"),
    path("history/<int:pk>/", HistoryDetailView.as_view(), name="history-detail"),
    path("history/<int:pk>/image/", HistoryImageView.as_view(), name="history-image"),
]
